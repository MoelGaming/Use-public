//
//  FoodRepository.swift
//  Use
//
//  Created by Use project contributors on 05/08/2026.
//

import Foundation
import SwiftData

/// Owns multi-step food mutations: add, update, the removal transaction
/// (history before active record deletion), undo, and the shelf-life
/// recalculation paths. The engine recomputes recommendations after mutation
/// and never writes the printed date. See `docs/ARCHITECTURE.md` section 7
/// and `docs/DATA_MODEL.md` sections 6–7.
@MainActor
final class FoodRepository {
    private let context: ModelContext
    private let clock: any AppClock
    private let engine: any ShelfLifeEngine
    private let calendar: Calendar
    private var ruleset: ShelfLifeRuleset
    private let saveChanges: () throws -> Void
    private var groceryUndoPermit: (sessionID: UUID, receipt: GroceryAddReceipt)?

    /// Invoked after every committed mutation that can change date urgency,
    /// so the notification coordinator can reschedule the daily summary
    /// (PRD-NOT-004). Runs after the commit: a scheduling failure can never
    /// roll back an inventory change.
    var onInventoryChange: (() -> Void)?

    init(
        context: ModelContext,
        clock: any AppClock,
        engine: (any ShelfLifeEngine)? = nil,
        calendar: Calendar = .current,
        ruleset: ShelfLifeRuleset? = nil,
        saveChanges: (() throws -> Void)? = nil
    ) {
        self.context = context
        self.clock = clock
        self.engine = engine ?? ShelfLifeEngineImplementation()
        self.calendar = calendar
        self.ruleset = ruleset ?? .empty
        self.saveChanges = saveChanges ?? { try context.save() }
    }

    /// Swaps the active ruleset (e.g. after a bundled rule update).
    func applyRuleset(_ ruleset: ShelfLifeRuleset) {
        self.ruleset = ruleset
    }

    // MARK: Add

    func addItem(
        genericName: String,
        categoryID: String,
        brand: String?,
        storageUnit: StorageUnitRecord,
        compartment: CompartmentRecord?,
        quantity: ItemQuantity?,
        dateChoice: ItemDateChoice,
        frozenAt: Date? = nil,
        manualRecommendationDate: Date? = nil,
        barcode: String? = nil,
        addedAt: Date,
        grocerySessionID: UUID? = nil
    ) throws -> FoodItemRecord {
        let name = try cleanedName(genericName)
        if let compartment, compartment.storageUnit?.id != storageUnit.id {
            throw UseError.invalidMove("The selected compartment does not belong to the selected storage unit.")
        }

        let item = FoodItemRecord(
            genericName: name,
            normalizedCategoryID: categoryID,
            brand: cleanedOptional(brand),
            barcode: cleanedOptional(barcode),
            storageUnit: storageUnit,
            compartment: compartment,
            placementOrder: try FoodItemRecord.nextPlacementOrder(in: storageUnit, compartment: compartment),
            addedAt: addedAt,
            frozenAt: frozenAt,
            quantityKind: quantity?.kind,
            quantityValue: quantity?.value,
            quantityUnitRaw: quantity?.unit
        )
        item.manualRecommendationDate = manualRecommendationDate
        apply(dateChoice, to: item)
        recalculate(item)
        context.insert(item)
        try commit()
        // Issue the permit only after this exact add is durable.
        if let grocerySessionID, let receipt = GroceryAddReceipt(record: item) {
            groceryUndoPermit = (grocerySessionID, receipt)
        } else {
            groceryUndoPermit = nil
        }
        notifyInventoryChange()
        return item
    }

    // MARK: Edit

    func updateItem(
        _ item: FoodItemRecord,
        genericName: String,
        categoryID: String,
        brand: String?,
        storageUnit: StorageUnitRecord,
        compartment: CompartmentRecord?,
        quantity: ItemQuantity?,
        dateChoice: ItemDateChoice,
        frozenAt: Date? = nil,
        manualRecommendationDate: Date? = nil
    ) throws {
        if let compartment, compartment.storageUnit?.id != storageUnit.id {
            throw UseError.invalidMove("The selected compartment does not belong to the selected storage unit.")
        }

        let name = try cleanedName(genericName)
        let destinationChanged = item.storageUnit?.id != storageUnit.id || item.compartment?.id != compartment?.id
        let nextOrder = destinationChanged
            ? try FoodItemRecord.nextPlacementOrder(in: storageUnit, compartment: compartment)
            : item.placementOrder
        item.genericName = name
        item.normalizedCategoryID = categoryID
        item.brand = cleanedOptional(brand)
        item.storageUnit = storageUnit
        item.compartment = compartment
        item.placementOrder = nextOrder
        item.quantityKindRaw = quantity?.kind.rawValue
        item.quantityValue = quantity?.value
        item.quantityUnitRaw = quantity?.unit
        item.frozenAt = frozenAt
        item.manualRecommendationDate = manualRecommendationDate
        apply(dateChoice, to: item)
        recalculate(item)
        item.modifiedAt = clock.now()
        try commit()
        notifyInventoryChange()
    }

    // MARK: Remaining quantity

    /// A finite fraction from zero (empty) to one (full); nil is unknown.
    /// This does not remove a record or change the original package quantity.
    func setRemainingFraction(_ item: FoodItemRecord, fraction: Decimal?) throws {
        if let fraction, fraction.isNaN || fraction < 0 || fraction > 1 {
            throw UseError.invalidRemainingFraction
        }
        guard try context.fetch(FetchDescriptor<FoodItemRecord>()).contains(where: { $0 === item }) else {
            throw UseError.notFound
        }
        guard item.remainingFraction != fraction else { return }
        item.remainingFraction = fraction
        item.modifiedAt = clock.now()
        try commit()
        notifyInventoryChange()
    }

    // MARK: Mark as opened

    /// PRD-OPE-003: opening preserves the printed date and recalculates the
    /// visible recommendation immediately.
    func markOpened(_ item: FoodItemRecord, openedAt: Date) throws {
        item.openedAt = openedAt
        recalculate(item)
        item.modifiedAt = clock.now()
        try commit()
        notifyInventoryChange()
    }

    /// PRD-OPE-002: the opening date is editable and recalculates.
    func updateOpenedDate(_ item: FoodItemRecord, openedAt: Date) throws {
        item.openedAt = openedAt
        recalculate(item)
        item.modifiedAt = clock.now()
        try commit()
        notifyInventoryChange()
    }

    /// PRD-OPE-004: undo or edit the opening event.
    func clearOpened(_ item: FoodItemRecord) throws {
        item.openedAt = nil
        recalculate(item)
        item.modifiedAt = clock.now()
        try commit()
        notifyInventoryChange()
    }

    // MARK: Manual override

    /// PRD-SHE-006: a manual recommendation outranks automated recalculation.
    func setManualRecommendation(_ item: FoodItemRecord, date: Date?) throws {
        item.manualRecommendationDate = date
        recalculate(item)
        item.modifiedAt = clock.now()
        try commit()
        notifyInventoryChange()
    }

    /// PRD-SHE-006: recalculates estimate-driven items after a ruleset change,
    /// skipping manual overrides and never touching printed dates.
    @discardableResult
    func recalculateEstimateDrivenItems() throws -> Bool {
        let items = try context.fetch(FetchDescriptor<FoodItemRecord>())
        var changed = false
        for item in items where item.manualRecommendationDate == nil {
            changed = recalculate(item) || changed
        }
        if changed {
            try commit()
            notifyInventoryChange()
        }
        return changed
    }

    // MARK: Removal transaction

    /// PRD-REM-003: stage the history event before deleting the active item,
    /// then persist both together. Returns the undo token for PRD-REM-004.
    func removeItem(_ item: FoodItemRecord, reason: RemovalReason) throws -> UUID {
        // A delayed or repeated UI action may hold a deleted model. Do not
        // access its stored properties until it is known to be active.
        guard try context.fetch(FetchDescriptor<FoodItemRecord>()).contains(where: { $0 === item }) else {
            throw UseError.notFound
        }
        let itemID = item.id
        let prior = FetchDescriptor<FoodHistoryEventRecord>(
            predicate: #Predicate { $0.sourceFoodItemID == itemID }
        )
        // Old two-save transactions could leave both records behind. Preserve
        // the evidence and refuse another removal until it is reconciled.
        guard try context.fetch(prior).isEmpty else {
            throw UseError.persistence("An earlier removal conflicts with this active item. No changes were saved.")
        }
        let undoToken = UUID()
        let now = clock.now()
        let event = FoodHistoryEventRecord(
            sourceFoodItemID: item.id,
            genericNameSnapshot: item.genericName,
            normalizedCategoryIDSnapshot: item.normalizedCategoryID,
            brandSnapshot: item.brand,
            storageKind: item.storageUnit?.kind ?? .fridge,
            storageUnitNameSnapshot: item.storageUnit?.name ?? "",
            compartmentNameSnapshot: item.compartment?.name,
            addedAtSnapshot: item.addedAt,
            printedDateSnapshot: item.printedDate,
            printedDateKind: item.printedDateKind,
            recommendationDateSnapshot: item.computedRecommendationDate,
            recommendationBasis: item.recommendationBasis,
            openedAtSnapshot: item.openedAt,
            frozenAtSnapshot: item.frozenAt,
            manualRecommendationDateSnapshot: item.manualRecommendationDate,
            removedAt: now,
            removalReason: reason,
            quantityKind: item.quantityKind,
            quantityValueSnapshot: item.quantityValue,
            wasPastRecommendation: wasPastRecommendation(item, now: now),
            undoToken: undoToken
        )
        context.insert(event)
        context.delete(item)
        try commit()
        notifyInventoryChange()
        return undoToken
    }

    // MARK: Undo

    /// Reconstructs the removed item from its history snapshot and recomputes
    /// its recommendation. Location is restored when the unit and compartment
    /// still exist; otherwise the item stays attached to its storage unit in
    /// the unassigned area. The history event is removed so statistics never
    /// double count (PRD-REM-004). Returns false when already undone.
    func undoRemoval(undoToken: UUID) throws -> Bool {
        let descriptor = FetchDescriptor<FoodHistoryEventRecord>(
            predicate: #Predicate { $0.undoToken == undoToken }
        )
        guard let event = try context.fetch(descriptor).first else {
            return false
        }

        let itemID = event.sourceFoodItemID
        let active = FetchDescriptor<FoodItemRecord>(
            predicate: #Predicate { $0.id == itemID }
        )
        // Never overwrite or duplicate an active record from a legacy
        // partially committed undo.
        guard try context.fetch(active).isEmpty else {
            throw UseError.undoUnavailable
        }

        let units = try context.fetch(FetchDescriptor<StorageUnitRecord>())
        let unit = units.first {
            $0.kind == event.storageKind && $0.name == event.storageUnitNameSnapshot
        } ?? createUnit(for: event)

        let compartment = unit.compartments.first {
            $0.name == event.compartmentNameSnapshot
        }

        let item = FoodItemRecord(
            id: event.sourceFoodItemID,
            genericName: event.genericNameSnapshot,
            normalizedCategoryID: event.normalizedCategoryIDSnapshot,
            brand: event.brandSnapshot,
            storageUnit: unit,
            compartment: compartment,
            placementOrder: try FoodItemRecord.nextPlacementOrder(in: unit, compartment: compartment),
            addedAt: event.addedAtSnapshot,
            frozenAt: event.frozenAtSnapshot,
            printedDate: event.printedDateSnapshot,
            printedDateKind: event.printedDateKind,
            openedAt: event.openedAtSnapshot,
            manualRecommendationDate: event.manualRecommendationDateSnapshot,
            quantityKind: event.quantityKind,
            quantityValue: event.quantityValueSnapshot
        )
        recalculate(item)
        context.insert(item)
        context.delete(event)
        try commit()
        notifyInventoryChange()
        return true
    }

    // MARK: Grocery session undo

    /// This is not a food removal: only a newly added, unchanged item with
    /// the exact in-memory receipt can be undone. No removal event is created
    /// or deleted, so Insights does not treat an accidental add as waste/use.
    func undoGroceryAdd(_ receipt: GroceryAddReceipt, sessionID: UUID) throws {
        guard let permit = groceryUndoPermit,
              permit.sessionID == sessionID, permit.receipt == receipt else {
            throw UseError.undoUnavailable
        }
        let id = receipt.itemID
        let descriptor = FetchDescriptor<FoodItemRecord>(predicate: #Predicate { $0.id == id })
        let items = try context.fetch(descriptor)
        guard items.count == 1, let item = items.first,
              GroceryAddReceipt(record: item) == receipt else {
            throw UseError.undoUnavailable
        }
        let history = FetchDescriptor<FoodHistoryEventRecord>(predicate: #Predicate { $0.sourceFoodItemID == id })
        guard try context.fetch(history).isEmpty else {
            throw UseError.undoUnavailable
        }
        context.delete(item)
        try commit()
        groceryUndoPermit = nil
        notifyInventoryChange()
    }

    func finishGrocerySession(_ sessionID: UUID) {
        if groceryUndoPermit?.sessionID == sessionID {
            groceryUndoPermit = nil
        }
    }

    // MARK: History

    /// PRD-INS-003 / PRD-SET-001: clears removal history without touching
    /// active inventory. Pending undo tokens become invalid; `undoRemoval`
    /// degrades to a no-op for them.
    func clearHistory() throws {
        let events = try context.fetch(FetchDescriptor<FoodHistoryEventRecord>())
        for event in events {
            context.delete(event)
        }
        try commit()
    }

    // MARK: Recommendation helpers

    /// Sets the item's date inputs from an explicit user choice and then lets
    /// the engine compute the recommendation. Only the printed date fields are
    /// mutated here.
    private func apply(_ choice: ItemDateChoice, to item: FoodItemRecord) {
        switch choice {
        case .reviewLater:
            item.printedDate = nil
            item.printedDateKindRaw = nil
        case .manual(let date, let kind):
            item.printedDate = date
            item.printedDateKindRaw = kind.rawValue
        }
    }

    /// Runs the engine and writes the typed result. Returns true when any
    /// stored field changed (used to avoid churn during bulk recalculation).
    @discardableResult
    private func recalculate(_ item: FoodItemRecord) -> Bool {
        let input = item.shelfLifeInput(ruleset: ruleset, now: clock.now(), calendar: calendar)
        let result = engine.recommendation(for: input)

        let changed =
            item.computedRecommendationDate != result.date
            || item.recommendationBasisRaw != result.basis.rawValue
            || item.recommendationClassificationRaw != result.classification.rawValue
            || item.recommendationConfidenceRaw != result.confidence.rawValue
            || item.ruleID != result.ruleID
            || item.needsReview != result.needsReview
            || item.calculationVersion != result.calculationVersion

        item.computedRecommendationDate = result.date
        item.recommendationBasisRaw = result.basis.rawValue
        item.recommendationClassificationRaw = result.classification.rawValue
        item.recommendationConfidenceRaw = result.confidence.rawValue
        item.ruleID = result.ruleID
        item.calculationVersion = result.calculationVersion
        item.needsReview = result.needsReview
        return changed
    }

    /// Local-calendar comparison so "past" means a previous calendar day, not
    /// simply 24 elapsed hours across a daylight-saving transition.
    private func wasPastRecommendation(_ item: FoodItemRecord, now: Date) -> Bool {
        guard let recommendation = item.computedRecommendationDate else { return false }
        return calendar.startOfDay(for: recommendation) < calendar.startOfDay(for: now)
    }

    private func createUnit(for event: FoodHistoryEventRecord) -> StorageUnitRecord {
        let unit = StorageUnitRecord(
            name: event.storageUnitNameSnapshot.isEmpty ? "Recovered" : event.storageUnitNameSnapshot,
            kind: event.storageKind
        )
        context.insert(unit)
        return unit
    }

    private func cleanedName(_ name: String) throws -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw UseError.emptyName }
        return trimmed
    }

    private func cleanedOptional(_ value: String?) -> String? {
        guard let value else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    private func commit() throws {
        do {
            try saveChanges()
        } catch {
            context.rollback()
            throw UseError.persistence(error.localizedDescription)
        }
    }

    /// PRD-NOT-004: surfaces a committed inventory change so the daily summary
    /// can be rescheduled with fresh content.
    private func notifyInventoryChange() {
        onInventoryChange?()
    }
}