import Foundation
import Testing
@testable import Use

@MainActor
struct InventorySearchTests {
    private let fridge = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!
    private let secondFridge = UUID(uuidString: "00000000-0000-0000-0000-000000000002")!

    private func entry(_ index: Int, name: String = "Crème", category: String = "dairy",
                       unit: UUID? = nil, zone: String? = nil) -> InventorySearchEntry {
        InventorySearchEntry(
            id: UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", index))!,
            name: name, brand: "Local Brand", categoryID: category,
            categoryName: category == "dairy" ? "Dairy" : "Fruit",
            unitID: unit, unitName: unit == nil ? nil : "Kitchen fridge", zoneName: zone
        )
    }

    @Test func accentsCaseAndTermsAcrossFields() {
        let a = entry(1, unit: fridge, zone: "Top shelf")
        let b = entry(2, name: "Apple", category: "fruit", unit: fridge)
        let filter = InventorySearchFilter(text: "CREME  top  brand")
        #expect(InventorySearch.results([b, a], filter: filter) == [a])
    }

    @Test func filtersUseIdentifiersNotDisplayNames() {
        let a = entry(1, unit: fridge)
        let b = entry(2, unit: secondFridge)
        let c = entry(3, name: "Apple", category: "fruit", unit: fridge)
        let filter = InventorySearchFilter(categoryID: "dairy", unitID: fridge)
        #expect(InventorySearch.results([a, b, c], filter: filter) == [a])
    }

    @Test func unassignedAndStableTieOrdering() {
        let a = entry(1, unit: fridge)
        let b = entry(2, unit: fridge)
        let c = entry(3, unit: fridge, zone: "Shelf")
        let filter = InventorySearchFilter(unassignedOnly: true)
        #expect(InventorySearch.results([c, b, a], filter: filter) == [a, b])
    }

    @Test func unknownAndZeroRemainingAreDistinct() {
        #expect(InventorySearch.remainingLabel(nil) == nil)
        #expect(InventorySearch.remainingLabel(0) == "0% remaining")
        #expect(InventorySearch.remainingLabel(Decimal(string: "0.5")) == "50% remaining")
        #expect(InventorySearch.remainingLabel(-1) == nil)
        #expect(InventorySearch.remainingLabel(2) == nil)
    }

    @Test func deterministicThousandItemsWithoutMutation() {
        let entries = (1...1_000).reversed().map { entry($0, unit: fridge) }
        let results = InventorySearch.results(entries, filter: .init(text: "creme"))
        #expect(results.count == 1_000)
        #expect(results == Array(entries.reversed()))
        #expect(entries.first?.id == results.last?.id)
    }
}
