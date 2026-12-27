//
//  StorageRepository.swift
//  Use
//
//  Created by Use project contributors on 05/08/2026.
//

import Foundation
import SwiftData

/// Owns multi-step storage mutations: unit and compartment lifecycle,
/// reordering, and safe deletion guards. Views never perform these writes
/// directly. See `docs/ARCHITECTURE.md` section 7.
@MainActor
final class StorageRepository {
    private let context: ModelContext
    private let clock: any AppClock
    private let saveChanges: () throws -> Void

    init(context: ModelContext, clock: any AppClock, saveChanges: (() throws -> Void)? = nil) {
        self.context = context
        self.clock = clock
        self.saveChanges = saveChanges ?? { try context.save() }
    }

    // MARK: Units

    func units() throws -> [StorageUnitRecord] {
        try context.fetch(FetchDescriptor<StorageUnitRecord>(sortBy: [SortDescriptor(\.sortIndex)]))
    }

    func createUnit(name: String, kind: StorageKind) throws -> StorageUnitRecord {
        try createUnit(name: name, kind: kind, startingLayout: .empty)
    }

    /// PRD-ONB-002: creates a unit and applies a starting layout template in
    /// one transaction.
    @discardableResult
    func createUnit(
        name: String,
        kind: StorageKind,
        startingLayout: StartingLayout
    ) throws -> StorageUnitRecord {
        let trimmed = try cleanedName(name)
        let existing = try units()
        let layout = try validatedStartingLayout(startingLayout)
        let unit = StorageUnitRecord(
            name: trimmed,
            kind: kind,
            sortIndex: existing.count
        )
        context.insert(unit)
        stageStartingLayout(layout, in: unit)
        try commit()
        return unit
    }

    /// Applies a starting layout template to a unit. A no-op when the unit
    /// already has compartments, so re-applying never duplicates zones.
    /// See `docs/PRD_V1.md` section 5.
    @discardableResult
    func applyStartingLayout(_ template: StartingLayout, to unit: StorageUnitRecord) throws -> Bool {
        guard unit.compartments.isEmpty else { return false }
        let layout = try validatedStartingLayout(template)
        guard !layout.isEmpty else { return false }
        stageStartingLayout(layout, in: unit)
        try commit()
        return true
    }

    private func validatedStartingLayout(_ template: StartingLayout) throws -> [TemplateCompartment] {
        let layout = LayoutTemplates.compartments(for: template)
        for entry in layout {
            try LayoutTemplates.validate(entry.rect)
        }
        return layout
    }

    /// Validation and reads have completed before any changes are staged.
    private func stageStartingLayout(_ layout: [TemplateCompartment], in unit: StorageUnitRecord) {
        for (index, entry) in layout.enumerated() {
            let compartment = CompartmentRecord(
                name: entry.name,
                kind: entry.kind,
                storageUnit: unit,
                sortIndex: index,
                normalizedX: entry.rect.x,
                normalizedY: entry.rect.y,
                normalizedWidth: entry.rect.width,
                normalizedHeight: entry.rect.height
            )
            context.insert(compartment)
        }
        if !layout.isEmpty {
            unit.layoutVersion += 1
            unit.modifiedAt = clock.now()
        }
    }

    func renameUnit(_ unit: StorageUnitRecord, name: String) throws {
        unit.name = try cleanedName(name)
        unit.modifiedAt = clock.now()
        try commit()
    }

    /// PRD-STO-004 / DATA_MODEL section 4: a unit cannot be deleted while
    /// active items remain. Items must be moved or removed first.
    func deleteUnit(_ unit: StorageUnitRecord) throws {
        guard unit.items.isEmpty else {
            throw UseError.storageNotEmpty(name: unit.name)
        }
        context.delete(unit)
        try reindex(try units())
        try commit()
    }

    func reorderUnits(_ ordered: [StorageUnitRecord]) throws {
        try reindex(ordered)
        try commit()
    }

    // MARK: Compartments

    func createCompartment(
        name: String,
        kind: CompartmentKind,
        in unit: StorageUnitRecord
    ) throws -> CompartmentRecord {
        let trimmed = try cleanedName(name)
        let siblings = unit.compartments.sorted { $0.sortIndex < $1.sortIndex }
        let count = siblings.count + 1

        // Re-tile every existing sibling plus the new compartment so the
        // frame covers the canvas exactly (templates tile by count).
        let siblingRects = try siblings.enumerated().map { index, sibling in
            let rect = try LayoutTemplates.rect(kind: sibling.kind, index: index, count: count)
            try LayoutTemplates.validate(rect)
            return rect
        }

        let rect = try LayoutTemplates.rect(kind: kind, index: siblings.count, count: count)
        try LayoutTemplates.validate(rect)

        for (sibling, siblingRect) in zip(siblings, siblingRects) {
            sibling.normalizedX = siblingRect.x
            sibling.normalizedY = siblingRect.y
            sibling.normalizedWidth = siblingRect.width
            sibling.normalizedHeight = siblingRect.height
        }

        let compartment = CompartmentRecord(
            name: trimmed,
            kind: kind,
            storageUnit: unit,
            sortIndex: siblings.count,
            normalizedX: rect.x,
            normalizedY: rect.y,
            normalizedWidth: rect.width,
            normalizedHeight: rect.height
        )
        context.insert(compartment)
        unit.layoutVersion += 1
        unit.modifiedAt = clock.now()
        try commit()
        return compartment
    }

    func renameCompartment(_ compartment: CompartmentRecord, name: String) throws {
        compartment.name = try cleanedName(name)
        compartment.modifiedAt = clock.now()
        try commit()
    }

    /// A compartment cannot be deleted while items remain. Items must be
    /// moved to another compartment or to the unassigned area first.
    func deleteCompartment(_ compartment: CompartmentRecord) throws {
        guard compartment.items.isEmpty else {
            throw UseError.compartmentNotEmpty(name: compartment.name)
        }
        let unit = compartment.storageUnit
        let deletedID = compartment.id
        context.delete(compartment)
        if let unit {
            unit.layoutVersion += 1
            unit.modifiedAt = clock.now()
            let remaining = unit.compartments
                .filter { $0.id != deletedID }
                .sorted { $0.sortIndex < $1.sortIndex }
            try reindex(remaining)
        }
        try commit()
    }

    func reorderCompartments(in unit: StorageUnitRecord, ordered: [CompartmentRecord]) throws {
        try reindex(ordered)
        unit.layoutVersion += 1
        unit.modifiedAt = clock.now()
        try commit()
    }

    /// PRD-STO-003 / PRD-STO-004: persists the normalized rectangles of a
    /// unit's compartments after layout editing. Zero-sized or out-of-canvas
    /// rects are rejected, foreign or missing compartments are rejected, and
    /// the layout version bumps so every related view refreshes.
    func updateLayout(for unit: StorageUnitRecord, rects: [UUID: CompartmentRect]) throws {
        // Validate the entire input before touching any persistent model.
        // A rejected layout must not leave dirty records for a later autosave.
        let compartments = unit.compartments
        let validated = try LayoutTemplates.validatedRects(rects, for: compartments.map(\.id))

        for (compartment, rect) in zip(compartments, validated) {
            compartment.normalizedX = rect.x
            compartment.normalizedY = rect.y
            compartment.normalizedWidth = rect.width
            compartment.normalizedHeight = rect.height
            compartment.modifiedAt = clock.now()
        }
        unit.layoutVersion += 1
        unit.modifiedAt = clock.now()
        try commit()
    }

    // MARK: Item movement

    /// PRD-MAP-002/003: moves an item to a compartment, or to the unassigned
    /// area when `compartment` is nil. Compartments from another unit are
    /// rejected, ordering is the arrival order, and a failed commit rolls
    /// back so the original location is restored.
    func moveItem(_ item: FoodItemRecord, to compartment: CompartmentRecord?) throws {
        guard let unit = item.storageUnit else {
            throw UseError.invalidMove("This item is not attached to a storage unit.")
        }
        if let compartment, compartment.storageUnit?.id != unit.id {
            throw UseError.invalidMove("Items can only be moved within the same storage unit.")
        }
        // Moving back into the same compartment (or already unassigned) is a
        // no-op: intra-compartment drag reordering is out of scope for v1.
        if item.compartment?.id == compartment?.id {
            return
        }
        let nextOrder = try FoodItemRecord.nextPlacementOrder(in: unit, compartment: compartment)
        item.compartment = compartment
        item.placementOrder = nextOrder
        item.modifiedAt = clock.now()
        try commit()
    }

    // MARK: Helpers

    private func reindex(_ ordered: [StorageUnitRecord]) throws {
        for (index, unit) in ordered.enumerated() {
            unit.sortIndex = index
            unit.modifiedAt = clock.now()
        }
    }

    private func reindex(_ ordered: [CompartmentRecord]) throws {
        for (index, compartment) in ordered.enumerated() {
            compartment.sortIndex = index
            compartment.modifiedAt = clock.now()
        }
    }

    private func cleanedName(_ name: String) throws -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw UseError.emptyName }
        return trimmed
    }

    private func commit() throws {
        do {
            try saveChanges()
        } catch {
            context.rollback()
            throw UseError.persistence(error.localizedDescription)
        }
    }
}