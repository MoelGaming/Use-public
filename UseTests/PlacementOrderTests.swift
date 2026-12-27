import Foundation
import Testing
@testable import Use

struct PlacementOrderTests {
    @Test func appendsAfterMaximumRatherThanCount() throws {
        #expect(try PlacementOrder.next(after: []) == 0)
        #expect(try PlacementOrder.next(after: [0, 5, 5]) == 6)
        #expect(try PlacementOrder.next(after: [-9, -4]) == 0)
        #expect(try PlacementOrder.next(after: [.nan, -.infinity, .infinity, 8]) == 9)
    }

    @Test func extremeRankCannotCreateCollisionOrOverflow() throws {
        let large = 1e20
        #expect(try PlacementOrder.next(after: [large]) == large.nextUp)
        #expect(throws: UseError.self) {
            try PlacementOrder.next(after: [Double.greatestFiniteMagnitude])
        }
    }

    @Test func tiesAreDeterministicAcrossInputOrders() {
        let low = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!
        let high = UUID(uuidString: "00000000-0000-0000-0000-000000000002")!
        let earlier = Date(timeIntervalSince1970: 1)
        let later = Date(timeIntervalSince1970: 2)
        #expect(PlacementOrder.precedes(order: 5, addedAt: earlier, id: high,
                                       order: 5, addedAt: later, id: low))
        #expect(PlacementOrder.precedes(order: 5, addedAt: earlier, id: low,
                                       order: 5, addedAt: earlier, id: high))
        #expect(!PlacementOrder.precedes(order: 5, addedAt: earlier, id: high,
                                        order: 5, addedAt: earlier, id: low))
        #expect(PlacementOrder.precedes(order: .nan, addedAt: later, id: high,
                                       order: 0, addedAt: earlier, id: low))
        #expect(!PlacementOrder.precedes(order: .infinity, addedAt: earlier, id: low,
                                        order: .nan, addedAt: earlier, id: low))
    }
}
