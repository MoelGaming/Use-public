import Foundation

/// Arrival order within one storage unit and one compartment (nil is the
/// unassigned zone). Gaps and legacy ties need not be rewritten.
enum PlacementOrder {
    static func next(after existing: [Double]) throws -> Double {
        let maximum = existing.filter(\.isFinite).max() ?? -1
        let ordinaryNext = max(0, maximum + 1)
        if ordinaryNext.isFinite && ordinaryNext > maximum {
            return ordinaryNext
        }
        // Large imported values may have no representable +1 increment.
        // Never introduce another tie or an infinite order.
        let preciseNext = maximum.nextUp
        guard preciseNext.isFinite, preciseNext > maximum else {
            throw UseError.invalidMove("The selected zone has no available placement order.")
        }
        return preciseNext
    }

    /// Stable rendering for pre-existing ties, including malformed legacy
    /// non-finite ranks. Invalid ranks precede valid ranks; no records vanish.
    static func precedes(
        order lhs: Double, addedAt lhsDate: Date, id lhsID: UUID,
        order rhs: Double, addedAt rhsDate: Date, id rhsID: UUID
    ) -> Bool {
        if lhs.isFinite != rhs.isFinite { return !lhs.isFinite }
        if lhs.isFinite, lhs != rhs { return lhs < rhs }
        if lhsDate != rhsDate { return lhsDate < rhsDate }
        return lhsID.uuidString < rhsID.uuidString
    }
}
