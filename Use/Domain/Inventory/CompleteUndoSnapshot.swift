import Foundation

/// Future V2 reconstruction input, separate from the active V1 model.
/// Stores original inputs only; derived recommendation values must be
/// recalculated with the current shelf-life engine at actual restore.
/// This value does not persist, migrate, or mutate the live database.
struct CompleteUndoSnapshot: Equatable, Sendable {
    let sourceID: UUID
    let name: String
    let categoryID: String
    let brand: String?
    let barcode: String?
    let iconID: String
    let unitID: UUID
    let compartmentID: UUID?
    let placementOrder: Double
    let addedAt: Date
    let modifiedAt: Date
    let frozenAt: Date?
    let printedDate: Date?
    let printedDateKindRaw: String?
    let openedAt: Date?
    let manualRecommendationDate: Date?
    let quantityKindRaw: String?
    let quantityValue: Decimal?
    let quantityUnit: String?
    let remainingFraction: Decimal?
    let packageAmountText: String?
    let notes: String?
    let sourceProductName: String?
}

/// Read-only restore plan. Keep the durable history event if the source is
/// ambiguous, already active, or the original unit is gone. An explicit
/// recovery choice is validated again against live identities.
enum CompleteUndoDestination: Equatable, Sendable {
    case restore(unitID: UUID, compartmentID: UUID?, originalZone: Bool)
    case needsExplicitDestination
    case conflict
}

enum CompleteUndoPlanner {
    static func destination(
        snapshot: CompleteUndoSnapshot,
        activeIDs: Set<UUID>,
        matchingHistoryCount: Int,
        unitIDs: Set<UUID>,
        compartmentOwners: [UUID: UUID],
        explicitRecovery: GroceryDestination? = nil
    ) -> CompleteUndoDestination {
        guard !activeIDs.contains(snapshot.sourceID), matchingHistoryCount == 1 else {
            return .conflict
        }
        if unitIDs.contains(snapshot.unitID) {
            if let zone = snapshot.compartmentID {
                guard compartmentOwners[zone] == snapshot.unitID else {
                    return .restore(unitID: snapshot.unitID, compartmentID: nil, originalZone: false)
                }
                return .restore(unitID: snapshot.unitID, compartmentID: zone, originalZone: true)
            }
            return .restore(unitID: snapshot.unitID, compartmentID: nil, originalZone: true)
        }
        guard let explicitRecovery, unitIDs.contains(explicitRecovery.unitID) else {
            return .needsExplicitDestination
        }
        if let zone = explicitRecovery.compartmentID, compartmentOwners[zone] != explicitRecovery.unitID {
            return .needsExplicitDestination
        }
        return .restore(unitID: explicitRecovery.unitID,
                        compartmentID: explicitRecovery.compartmentID, originalZone: false)
    }

    /// The caller supplies live ranks from the resolved destination only.
    /// A valid vacant original rank is preserved when the zone is identical;
    /// otherwise use the same safe append policy as current add and move.
    static func rank(snapshot: CompleteUndoSnapshot, originalZone: Bool, occupied: [Double]) throws -> Double {
        if originalZone, snapshot.placementOrder.isFinite, snapshot.placementOrder >= 0,
           !occupied.contains(snapshot.placementOrder) {
            return snapshot.placementOrder
        }
        return try PlacementOrder.next(after: occupied)
    }
}
