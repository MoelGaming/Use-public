//
//  UseEnumsTests.swift
//  UseTests
//
//  Created by Use project contributors on 04/08/2026.
//

import Foundation
import Testing
@testable import Use

/// Guards the documented stable raw strings from `docs/DATA_MODEL.md` section 3.
/// Enum ordinal position must never be relied upon.
struct UseEnumsTests {
    @Test func storageKindRawStringsAreStable() {
        #expect(StorageKind.fridge.rawValue == "fridge")
        #expect(StorageKind.freezer.rawValue == "freezer")
    }

    @Test func compartmentKindRawStringsAreStable() {
        #expect(CompartmentKind.shelf.rawValue == "shelf")
        #expect(CompartmentKind.drawer.rawValue == "drawer")
        #expect(CompartmentKind.doorShelf.rawValue == "doorShelf")
        #expect(CompartmentKind.freezerDrawer.rawValue == "freezerDrawer")
        #expect(CompartmentKind.custom.rawValue == "custom")
    }

    @Test func printedDateKindRawStringsAreStable() {
        #expect(PrintedDateKind.useBy.rawValue == "useBy")
        #expect(PrintedDateKind.bestBefore.rawValue == "bestBefore")
        #expect(PrintedDateKind.unknown.rawValue == "unknown")
    }

    @Test func recommendationBasisRawStringsAreStable() {
        #expect(RecommendationBasis.printedUseBy.rawValue == "printedUseBy")
        #expect(RecommendationBasis.printedBestBefore.rawValue == "printedBestBefore")
        #expect(RecommendationBasis.openedEstimate.rawValue == "openedEstimate")
        #expect(RecommendationBasis.freezerQualityEstimate.rawValue == "freezerQualityEstimate")
        #expect(RecommendationBasis.manual.rawValue == "manual")
        #expect(RecommendationBasis.categoryEstimate.rawValue == "categoryEstimate")
        #expect(RecommendationBasis.requiresReview.rawValue == "requiresReview")
    }

    @Test func recommendationClassificationRawStringsAreStable() {
        #expect(RecommendationClassification.safety.rawValue == "safety")
        #expect(RecommendationClassification.quality.rawValue == "quality")
        #expect(RecommendationClassification.unknown.rawValue == "unknown")
    }

    @Test func recommendationConfidenceRawStringsAreStable() {
        #expect(RecommendationConfidence.high.rawValue == "high")
        #expect(RecommendationConfidence.medium.rawValue == "medium")
        #expect(RecommendationConfidence.low.rawValue == "low")
        #expect(RecommendationConfidence.manual.rawValue == "manual")
    }

    @Test func removalReasonRawStringsAreStable() {
        #expect(RemovalReason.used.rawValue == "used")
        #expect(RemovalReason.thrownAway.rawValue == "thrownAway")
        #expect(RemovalReason.expired.rawValue == "expired")
        #expect(RemovalReason.donated.rawValue == "donated")
    }

    @Test func quantityKindRawStringsAreStable() {
        #expect(QuantityKind.count.rawValue == "count")
        #expect(QuantityKind.mass.rawValue == "mass")
        #expect(QuantityKind.volume.rawValue == "volume")
        #expect(QuantityKind.fraction.rawValue == "fraction")
    }
}
