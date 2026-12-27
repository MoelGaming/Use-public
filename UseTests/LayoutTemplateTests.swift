//
//  LayoutTemplateTests.swift
//  UseTests
//
//  Created by Use project contributors on 05/08/2026.
//

import Foundation
import Testing
@testable import Use

/// Deterministic starting layouts and editor geometry from
/// `docs/TEST_PLAN.md` section 3 and PRD-ONB-002 / PRD-STO-004.
struct LayoutTemplateTests {
    @Test func emptyTemplateProducesNoCompartments() {
        let layout = LayoutTemplates.compartments(for: .empty)
        #expect(layout.isEmpty)
    }

    @Test func standardFridgeTilesTheCanvasExactly() throws {
        let layout = LayoutTemplates.compartments(for: .standardFridge)
        #expect(layout.count == 5)

        let kinds = layout.map(\.kind)
        #expect(kinds.filter { $0 == .shelf }.count == 2)
        #expect(kinds.filter { $0 == .drawer }.count == 1)
        #expect(kinds.filter { $0 == .doorShelf }.count == 2)

        #expect(layout[0].name == "Top shelf")
        #expect(layout[2].name == "Crisper drawer")
        #expect(layout[3].name == "Door shelf")
        #expect(layout[4].name == "Door shelf 2")

        let coveredArea = layout.reduce(0.0) { $0 + $1.rect.width * $1.rect.height }
        #expect(coveredArea == 1.0)

        for entry in layout {
            try LayoutTemplates.validate(entry.rect)
        }
    }

    @Test func standardFreezerTilesTheCanvasWithThreeDrawers() throws {
        let layout = LayoutTemplates.compartments(for: .standardFreezer)
        #expect(layout.count == 3)
        #expect(layout.allSatisfy { $0.kind == .freezerDrawer })
        #expect(layout.map(\.rect.height) == [1.0 / 3.0, 1.0 / 3.0, 1.0 / 3.0])
        #expect(layout[0].rect.y == 0)
        #expect(layout[1].rect.y == 1.0 / 3.0)
        #expect(layout[2].rect.y == 2.0 / 3.0)
        for entry in layout {
            try LayoutTemplates.validate(entry.rect)
        }
    }

    @Test func templateRectsNeverOverlap() {
        for template in [StartingLayout.standardFridge, .standardFreezer] {
            let layout = LayoutTemplates.compartments(for: template)
            for (index, entry) in layout.enumerated() {
                for other in layout[(index + 1)...] {
                    let a = entry.rect
                    let b = other.rect
                    let overlaps = a.x < b.x + b.width
                        && b.x < a.x + a.width
                        && a.y < b.y + b.height
                        && b.y < a.y + a.height
                    #expect(!overlaps, "\(template) rects overlap at index \(index)")
                }
            }
        }
    }

    @Test func recommendedTemplateMatchesStorageKind() {
        #expect(StartingLayout.recommended(for: .fridge) == .standardFridge)
        #expect(StartingLayout.recommended(for: .freezer) == .standardFreezer)
    }

    @Test func snappedRectsStayOnTheGridInsideTheCanvas() {
        let rect = CompartmentRect(x: 0.137, y: 0.262, width: 0.411, height: 0.488)
        let snapped = LayoutTemplates.snapped(rect)
        // Snapped coordinates are `n / gridSteps`, so the expected value must
        // use the same division form: `1.0 / 12.0 * 5` rounds to a different
        // Double bit pattern than `5.0 / 12.0`.
        #expect(snapped.x == 2.0 / 12.0)
        #expect(snapped.y == 3.0 / 12.0)
        #expect(snapped.width == 5.0 / 12.0)
        #expect(snapped.height == 6.0 / 12.0)
    }

    @Test func clampedRectsKeepMinimumSizeAndStayInsideTheCanvas() throws {
        let squeezed = LayoutTemplates.clamped(
            CompartmentRect(x: 0.98, y: 0.98, width: 0.5, height: 0.5)
        )
        try LayoutTemplates.validate(squeezed)
        #expect(squeezed.x + squeezed.width <= 1.00001)
        #expect(squeezed.y + squeezed.height <= 1.00001)
        #expect(squeezed.width >= LayoutTemplates.minimumExtent)
        #expect(squeezed.height >= LayoutTemplates.minimumExtent)
    }

    @Test func validateStillRejectsZeroSizedAndOutOfCanvasRects() throws {
        #expect(throws: UseError.invalidMove("Layout zones cannot have zero size.")) {
            try LayoutTemplates.validate(CompartmentRect(x: 0, y: 0, width: 0, height: 1))
        }
        #expect(throws: UseError.invalidMove("Layout must fit inside the storage canvas.")) {
            try LayoutTemplates.validate(CompartmentRect(x: 0, y: 0, width: 2, height: 1))
        }
    }

    @Test func validatedLayoutReturnsRectsInRequestedIDOrder() throws {
        let a = UUID()
        let b = UUID()
        let top = CompartmentRect(x: 0, y: 0, width: 1, height: 0.5)
        let bottom = CompartmentRect(x: 0, y: 0.5, width: 1, height: 0.5)
        #expect(try LayoutTemplates.validatedRects([a: top, b: bottom], for: [b, a]) == [bottom, top])
        #expect(try LayoutTemplates.validatedRects([:], for: []).isEmpty)
    }

    @Test func validatedLayoutRejectsMissingAndForeignZones() throws {
        let a = UUID()
        let b = UUID()
        let rect = CompartmentRect(x: 0, y: 0, width: 1, height: 1)
        #expect(throws: UseError.invalidMove("Every zone must be placed in the layout.")) {
            try LayoutTemplates.validatedRects([a: rect], for: [a, b])
        }
        #expect(throws: UseError.invalidMove("The layout contains a zone that does not belong to this storage unit.")) {
            try LayoutTemplates.validatedRects([a: rect, b: rect], for: [a])
        }
    }

    @Test func validatedLayoutRejectsLaterInvalidRectangle() throws {
        let a = UUID()
        let b = UUID()
        let rect = CompartmentRect(x: 0, y: 0, width: 1, height: 1)
        let invalid = CompartmentRect(x: 0, y: 0, width: 0, height: 1)
        #expect(throws: UseError.invalidMove("Layout zones cannot have zero size.")) {
            try LayoutTemplates.validatedRects([a: rect, b: invalid], for: [a, b])
        }
    }

}
