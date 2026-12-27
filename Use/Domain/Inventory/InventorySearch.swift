import Foundation

/// A read-only local index. No persistent models or network dependencies.
/// Keep IDs distinct even if two locations or foods share a display name.
struct InventorySearchEntry: Equatable, Sendable {
    let id: UUID
    let name: String
    let brand: String?
    let categoryID: String
    let categoryName: String
    let unitID: UUID?
    let unitName: String?
    let zoneName: String?
}

struct InventorySearchFilter: Equatable, Sendable {
    var text = ""
    var categoryID: String? = nil
    var unitID: UUID? = nil
    var unassignedOnly = false

    var isActive: Bool {
        !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
        categoryID != nil || unitID != nil || unassignedOnly
    }
}

enum InventorySearch {
    static func results(
        _ entries: [InventorySearchEntry],
        filter: InventorySearchFilter
    ) -> [InventorySearchEntry] {
        let terms = normalized(filter.text).split(whereSeparator: \.isWhitespace)
        // Fold text once per entry. Sorting must not repeatedly invoke
        // Unicode normalization in its O(n log n) comparator.
        let keyed = entries.compactMap { entry -> SearchKey? in
            if let categoryID = filter.categoryID, entry.categoryID != categoryID { return nil }
            if let unitID = filter.unitID, entry.unitID != unitID { return nil }
            if filter.unassignedOnly, entry.zoneName != nil { return nil }
            if !terms.isEmpty {
                let searchable = normalized([
                    entry.name, entry.brand, entry.categoryName, entry.unitName, entry.zoneName
                ].compactMap { $0 }.joined(separator: " "))
                guard terms.allSatisfy({ searchable.contains($0) }) else { return nil }
            }
            return SearchKey(entry: entry, name: normalized(entry.name),
                             unit: normalized(entry.unitName ?? ""),
                             zone: normalized(entry.zoneName ?? ""))
        }
        return keyed.sorted { lhs, rhs in
            if lhs.name != rhs.name { return lhs.name < rhs.name }
            if lhs.unit != rhs.unit { return lhs.unit < rhs.unit }
            if lhs.zone != rhs.zone { return lhs.zone < rhs.zone }
            return lhs.entry.id.uuidString < rhs.entry.id.uuidString
        }.map(\.entry)
    }

    private struct SearchKey {
        let entry: InventorySearchEntry
        let name: String
        let unit: String
        let zone: String
    }

    private static func normalized(_ value: String) -> String {
        value.folding(options: [.diacriticInsensitive, .caseInsensitive, .widthInsensitive],
                      locale: Locale(identifier: "en_US_POSIX"))
    }

    /// Keep an absent quantity/fraction absent; a remaining fraction of zero
    /// is meaningful and must not become "unknown". Invalid legacy values
    /// are ignored rather than rounded to a deceptively valid amount.
    static func remainingLabel(_ fraction: Decimal?) -> String? {
        guard let fraction, !fraction.isNaN, fraction >= 0, fraction <= 1 else { return nil }
        return "\(DecimalFormatter.string(from: fraction * 100))% remaining"
    }
}
