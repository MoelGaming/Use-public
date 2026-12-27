import Foundation
import Testing
@testable import Use

@MainActor
struct CompleteUndoPlannerTests {
    private let unit = UUID()
    private let zone = UUID()
    private let alternate = UUID()
    private let id = UUID()

    private func snapshot(fraction: Decimal? = 0, zone: UUID? = nil) -> CompleteUndoSnapshot {
        CompleteUndoSnapshot(sourceID: id, name: "Fixture", categoryID: "dairy",
                             brand: "Brand", barcode: "123", iconID: "milk",
                             unitID: unit, compartmentID: zone, placementOrder: 3,
                             addedAt: Date(timeIntervalSince1970: 1), modifiedAt: Date(timeIntervalSince1970: 2),
                             frozenAt: nil, printedDate: Date(timeIntervalSince1970: 3),
                             printedDateKindRaw: "bestBefore", openedAt: nil,
                             manualRecommendationDate: Date(timeIntervalSince1970: 4),
                             quantityKindRaw: "mass", quantityValue: 200, quantityUnit: "g",
                             remainingFraction: fraction, packageAmountText: "200 g",
                             notes: "Fixture notes", sourceProductName: "Original")
    }

    @Test func exactIDsSurviveRenamesAndDeletedZoneBecomesUnassigned() {
        let row = snapshot(zone: zone)
        #expect(CompleteUndoPlanner.destination(snapshot: row, activeIDs: [], matchingHistoryCount: 1,
                                                unitIDs: [unit, alternate], compartmentOwners: [zone: unit])
                == .restore(unitID: unit, compartmentID: zone, originalZone: true))
        #expect(CompleteUndoPlanner.destination(snapshot: row, activeIDs: [], matchingHistoryCount: 1,
                                                unitIDs: [unit, alternate], compartmentOwners: [zone: alternate])
                == .restore(unitID: unit, compartmentID: nil, originalZone: false))
    }

    @Test func missingUnitRequiresExplicitAndValidRecovery() {
        let row = snapshot(zone: zone)
        #expect(CompleteUndoPlanner.destination(snapshot: row, activeIDs: [], matchingHistoryCount: 1,
                                                unitIDs: [alternate], compartmentOwners: [:])
                == .needsExplicitDestination)
        let chosen = GroceryDestination(unitID: alternate, compartmentID: zone)
        #expect(CompleteUndoPlanner.destination(snapshot: row, activeIDs: [], matchingHistoryCount: 1,
                                                unitIDs: [alternate], compartmentOwners: [:], explicitRecovery: chosen)
                == .needsExplicitDestination)
        #expect(CompleteUndoPlanner.destination(snapshot: row, activeIDs: [], matchingHistoryCount: 1,
                                                unitIDs: [alternate], compartmentOwners: [zone: alternate], explicitRecovery: chosen)
                == .restore(unitID: alternate, compartmentID: zone, originalZone: false))
    }

    @Test func duplicateActiveOrHistoryRefusesRatherThanMerges() {
        let row = snapshot(zone: zone)
        #expect(CompleteUndoPlanner.destination(snapshot: row, activeIDs: [id], matchingHistoryCount: 1,
                                                unitIDs: [unit], compartmentOwners: [zone: unit]) == .conflict)
        #expect(CompleteUndoPlanner.destination(snapshot: row, activeIDs: [], matchingHistoryCount: 2,
                                                unitIDs: [unit], compartmentOwners: [zone: unit]) == .conflict)
    }

    @Test func originalVacantRankAndNilVersusZeroPreserved() throws {
        let full = snapshot(fraction: 0), unknown = snapshot(fraction: nil)
        #expect(full.remainingFraction == 0)
        #expect(unknown.remainingFraction == nil)
        #expect(try CompleteUndoPlanner.rank(snapshot: full, originalZone: true, occupied: [1, 2, 5]) == 3)
        #expect(try CompleteUndoPlanner.rank(snapshot: full, originalZone: true, occupied: [3, 5]) == 6)
        #expect(try CompleteUndoPlanner.rank(snapshot: full, originalZone: false, occupied: []) == 0)
    }
}
