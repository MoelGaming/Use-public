import Foundation
import Testing
@testable import Use

struct GrocerySessionTests {
    private func receipt(_ name: String, destination: GroceryDestination) -> GroceryAddReceipt {
        GroceryAddReceipt(itemID: UUID(), name: name, destination: destination,
                          addedAt: Date(timeIntervalSince1970: 1), modifiedAt: Date(timeIntervalSince1970: 1),
                          fields: [])
    }

    @Test func onlyCommittedDestinationsAreRecentAndBounded() throws {
        let destinations = (0..<7).map { _ in GroceryDestination(unitID: UUID(), compartmentID: UUID()) }
        var state = GroceryRecentDestinations()
        #expect(state.destinations.isEmpty)
        for destination in destinations {
            state.recordCommitted(destination)
        }
        let newest = Array(destinations.reversed().prefix(5))
        #expect(state.destinations == newest)
        state.recordCommitted(destinations[3])
        #expect(state.destinations.first == destinations[3])
        #expect(state.destinations.count == 5)
        #expect(Set(state.destinations).count == 5)
        let encoded = try state.encoded()
        #expect(GroceryRecentDestinations(data: encoded) == state)
        #expect(state.valid(among: [destinations[3], destinations[6]]) == [destinations[3], destinations[6]])
        #expect(state.valid(among: []).isEmpty)
        #expect(GroceryRecentDestinations(data: Data("broken".utf8)).destinations.isEmpty)
        #expect(GroceryRecentDestinations(data: Data(repeating: 0, count: 4097)).destinations.isEmpty)
    }

    @Test func undoOnlyLastCommittedAddAndDuplicateCallbackCannotRecount() {
        var session = GrocerySession()
        let destination = GroceryDestination(unitID: UUID(), compartmentID: nil)
        let first = receipt("Milk", destination: destination)
        let second = receipt("Bread", destination: destination)
        let result1 = session.recordCommittedAdd(first)
        #expect(result1)
        let result2 = session.recordCommittedAdd(second)
        #expect(result2)
        let result3 = !session.recordCommittedAdd(second)
        #expect(result3)
        #expect(session.addedCount == 2)
        let result4 = !session.recordCommittedUndo(first)
        #expect(result4)
        #expect(session.lastAdd == second)
        let result5 = session.recordCommittedUndo(second)
        #expect(result5)
        #expect(session.addedCount == 1)
        #expect(session.lastAdd == nil)
        let result6 = !session.recordCommittedUndo(second)
        #expect(result6)
        let result7 = !session.recordCommittedAdd(second)
        #expect(result7)
        let result8 = !session.recordCommittedUndo(first)
        #expect(result8)
    }

    @Test func saveWithoutReceiptCountsButCannotUndoWrongItem() {
        var session = GrocerySession()
        let first = receipt("Milk", destination: GroceryDestination(unitID: UUID(), compartmentID: nil))
        let result9 = session.recordCommittedAdd(first)
        #expect(result9)
        let result10 = session.recordCommittedAdd(itemID: UUID(), receipt: first)
        #expect(result10)
        #expect(session.addedCount == 2)
        #expect(session.lastAdd == nil)
        let result11 = !session.recordCommittedUndo(first)
        #expect(result11)
    }
}
