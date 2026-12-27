//
//  LayoutTemplates.swift
//  Use
//
//  Created by Use project contributors on 05/08/2026.
//

import Foundation

/// Normalized layout rectangle on the storage canvas (0...1 in both axes).
/// Coordinates are never screen points. See `docs/DATA_MODEL.md` section 5.
struct CompartmentRect: Equatable, Sendable {
    var x: Double
    var y: Double
    var width: Double
    var height: Double
}

/// Deterministic starting layouts for a new fridge or freezer (PRD-ONB-002).
/// Compartments produced by a template always tile the normalized canvas and
/// pass `LayoutTemplates.validate`.
enum StartingLayout: String, CaseIterable, Identifiable, Sendable {
    case empty
    case standardFridge
    case standardFreezer

    var id: Self { self }

    var title: String {
        switch self {
        case .empty: "Empty"
        case .standardFridge: "Standard fridge"
        case .standardFreezer: "Standard freezer"
        }
    }

    /// The template most fitting for a given kind, used as the picker default.
    static func recommended(for kind: StorageKind) -> StartingLayout {
        switch kind {
        case .fridge: .standardFridge
        case .freezer: .standardFreezer
        }
    }
}

/// One compartment produced by a starting layout template.
struct TemplateCompartment: Equatable, Sendable {
    let name: String
    let kind: CompartmentKind
    let rect: CompartmentRect
}

/// Deterministic layout geometry. Compartments can be stacked rows or door
/// columns; the free-form visual editor (milestone 4) reuses the same
/// normalized rects and validation.
enum LayoutTemplates {
    static func defaultName(for kind: CompartmentKind) -> String {
        switch kind {
        case .shelf: "Shelf"
        case .drawer: "Drawer"
        case .doorShelf: "Door shelf"
        case .freezerDrawer: "Drawer"
        case .custom: "Custom"
        }
    }

    /// Row layout: index 0 is the top row, rows have equal height.
    static func rect(kind: CompartmentKind, index: Int, count: Int) throws -> CompartmentRect {
        guard count >= 1 else { throw UseError.invalidSelection }
        guard index >= 0, index < count else { throw UseError.invalidSelection }
        let height = 1.0 / Double(count)
        return CompartmentRect(
            x: 0,
            y: Double(index) * height,
            width: 1,
            height: height
        )
    }

    // MARK: Starting layout templates

    /// Compartments produced by a starting template, ordered top-to-bottom.
    /// `standardFridge`: full-width shelves and a crisper drawer plus two
    /// door shelves in a right-hand door column; the template tiles the canvas
    /// exactly. `standardFreezer`: three equal full-width drawers.
    static func compartments(for template: StartingLayout) -> [TemplateCompartment] {
        switch template {
        case .empty:
            return []
        case .standardFridge:
            let drawer = 0.5
            return [
                TemplateCompartment(name: "Top shelf", kind: .shelf, rect: CompartmentRect(x: 0, y: 0, width: 0.7, height: 0.25)),
                TemplateCompartment(name: "Middle shelf", kind: .shelf, rect: CompartmentRect(x: 0, y: 0.25, width: 0.7, height: 0.25)),
                TemplateCompartment(name: "Crisper drawer", kind: .drawer, rect: CompartmentRect(x: 0, y: 0.5, width: 0.7, height: drawer)),
                TemplateCompartment(name: "Door shelf", kind: .doorShelf, rect: CompartmentRect(x: 0.7, y: 0, width: 0.3, height: 0.5)),
                TemplateCompartment(name: "Door shelf 2", kind: .doorShelf, rect: CompartmentRect(x: 0.7, y: 0.5, width: 0.3, height: 0.5)),
            ]
        case .standardFreezer:
            let height = 1.0 / 3.0
            return (0..<3).map { index in
                TemplateCompartment(
                    name: "Drawer \(index + 1)",
                    kind: .freezerDrawer,
                    rect: CompartmentRect(x: 0, y: Double(index) * height, width: 1, height: height)
                )
            }
        }
    }

    // MARK: Free-form editor geometry

    /// Minimum canvas extent for a compartment, equal to one grid step.
    /// Enforced by `clamped` so zero-sized layouts are impossible to make.
    static let gridSteps = 12
    static let minimumExtent = 1.0 / Double(gridSteps)

    /// Snaps every coordinate to a fixed grid and clamps into the canvas.
    static func snapped(_ rect: CompartmentRect) -> CompartmentRect {
        func snap(_ value: Double) -> Double {
            (value * Double(gridSteps)).rounded() / Double(gridSteps)
        }
        return clamped(CompartmentRect(
            x: snap(rect.x),
            y: snap(rect.y),
            width: snap(rect.width),
            height: snap(rect.height)
        ))
    }

    /// Keeps a rectangle inside the canvas with a minimum edge length. Used by
    /// the visual editor while dragging and resizing.
    static func clamped(_ rect: CompartmentRect) -> CompartmentRect {
        var width = max(rect.width, minimumExtent)
        var height = max(rect.height, minimumExtent)
        let x = Swift.min(Swift.max(rect.x, 0), 1 - minimumExtent)
        let y = Swift.min(Swift.max(rect.y, 0), 1 - minimumExtent)
        if x + width > 1 { width = 1 - x }
        if y + height > 1 { height = 1 - y }
        return CompartmentRect(x: x, y: y, width: width, height: height)
    }

    /// PRD-STO-004 acceptance: invalid zero-sized layout elements cannot be saved.
    static func validate(_ rect: CompartmentRect) throws {
        guard rect.width > 0, rect.height > 0 else {
            throw UseError.invalidMove("Layout zones cannot have zero size.")
        }
        guard
            rect.x >= 0, rect.y >= 0,
            rect.x + rect.width <= 1, rect.y + rect.height <= 1
        else {
            throw UseError.invalidMove("Layout must fit inside the storage canvas.")
        }
    }

    /// Validates a complete layout as values, returning rectangles in the
    /// exact compartment ID order supplied. No persisted state is accessed.
    static func validatedRects(_ rects: [UUID: CompartmentRect], for compartmentIDs: [UUID]) throws -> [CompartmentRect] {
        var remaining = rects
        var validated: [CompartmentRect] = []
        for id in compartmentIDs {
            guard let rect = remaining.removeValue(forKey: id) else {
                throw UseError.invalidMove("Every zone must be placed in the layout.")
            }
            try validate(rect)
            validated.append(rect)
        }
        guard remaining.isEmpty else {
            throw UseError.invalidMove("The layout contains a zone that does not belong to this storage unit.")
        }
        return validated
    }

}