import SwiftData
import SwiftUI

/// Accessible read-only route to any active item, including unassigned or
/// orphaned items. Filtering never changes storage or placement.
struct InventorySearchView: View {
    @Query private var items: [FoodItemRecord]
    @Query(sort: \StorageUnitRecord.sortIndex) private var units: [StorageUnitRecord]
    @State private var filter = InventorySearchFilter()

    var body: some View {
        let matches = InventorySearch.results(items.map(searchEntry), filter: filter)
        let byID = Dictionary(items.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        List {
            Section("Filter") {
                Picker("Category", selection: $filter.categoryID) {
                    Text("All categories").tag(nil as String?)
                    ForEach(FoodCatalog.categories) { category in
                        Text(category.title).tag(Optional(category.id))
                    }
                }
                .accessibilityIdentifier("inventory-category-filter")
                Picker("Storage", selection: $filter.unitID) {
                    Text("All storage").tag(nil as UUID?)
                    ForEach(units) { unit in
                        Text(unit.name).tag(Optional(unit.id))
                    }
                }
                .accessibilityIdentifier("inventory-storage-filter")
                Toggle("Unassigned zones only", isOn: $filter.unassignedOnly)
                if filter.isActive {
                    Button("Clear filters") { filter = InventorySearchFilter() }
                }
            }
            Section {
                if matches.isEmpty {
                    ContentUnavailableView(
                        items.isEmpty ? "No food yet" : "No matching food",
                        systemImage: "magnifyingglass",
                        description: Text(items.isEmpty
                                          ? "Add an item to find it here."
                                          : "Try another name or remove a filter.")
                    )
                } else {
                    ForEach(matches, id: \.id) { match in
                        if let item = byID[match.id] {
                            NavigationLink {
                                ItemDetailView(itemID: match.id)
                            } label: {
                                inventoryRow(item: item, entry: match)
                            }
                            .accessibilityIdentifier("inventory-result-\(match.id)")
                        }
                    }
                }
            } header: {
                Text("\(matches.count) \(matches.count == 1 ? "item" : "items")")
            }
        }
        .navigationTitle("Find food")
        .searchable(text: $filter.text, prompt: "Name, category or location")
        .onChange(of: units.map(\.id)) { _, ids in
            if let selected = filter.unitID, !ids.contains(selected) {
                filter.unitID = nil
            }
        }
    }

    private func searchEntry(_ item: FoodItemRecord) -> InventorySearchEntry {
        let category = FoodCatalog.category(for: item.normalizedCategoryID)
        return InventorySearchEntry(
            id: item.id, name: item.genericName, brand: item.brand,
            categoryID: category.id, categoryName: category.title,
            unitID: item.storageUnit?.id, unitName: item.storageUnit?.name,
            zoneName: item.compartment?.name
        )
    }

    private func inventoryRow(item: FoodItemRecord, entry: InventorySearchEntry) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(entry.name).font(UseTypography.bodyBold)
            Text([entry.categoryName, entry.unitName ?? "No storage", entry.zoneName ?? "Unassigned"]
                .joined(separator: " · "))
                .font(UseTypography.supporting)
                .foregroundStyle(UseColor.textSecondary)
            if let quantityText = quantityLabel(item) {
                Text(quantityText)
                    .font(UseTypography.supporting)
                    .foregroundStyle(UseColor.textSecondary)
            }
            DateBadge(item: item)
        }
        .frame(minHeight: UseMetrics.minimumTarget, alignment: .leading)
    }

    private func quantityLabel(_ item: FoodItemRecord) -> String? {
        let quantity: String?
        if let kind = item.quantityKind, let value = item.quantityValue, value > 0 {
            quantity = ItemQuantity(kind: kind, value: value, unit: item.quantityUnitRaw).displayText
        } else {
            quantity = nil
        }
        let components = [quantity, InventorySearch.remainingLabel(item.remainingFraction)].compactMap { $0 }
        return components.isEmpty ? nil : components.joined(separator: " · ")
    }
}
