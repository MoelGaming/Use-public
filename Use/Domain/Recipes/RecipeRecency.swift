import Foundation

/// A bounded local preference containing only recipe content identifiers and
/// display times. No inventory data, external network or SwiftData migration.
struct RecipeRecency: Codable, Equatable, Sendable {
    static let limits = (count: 32, days: 14)
    static let key = "use.recipeRecency.v1"
    private(set) var version = 1
    private(set) var entries: [String: Date] = [:]

    init() {}

    static func decode(_ data: Data?) -> RecipeRecency {
        guard let data, data.count <= 16_384,
              let value = try? JSONDecoder().decode(Self.self, from: data),
              value.version == 1, value.entries.count <= limits.count else { return Self() }
        return value
    }

    mutating func prune(now: Date, knownIDs: Set<String>) {
        let start = now.addingTimeInterval(-Double(Self.limits.days) * 86_400)
        entries = entries.filter {
            knownIDs.contains($0.key) && $0.key.utf8.count <= 128 &&
                $0.value >= start && $0.value <= now
        }
        let sorted = entries.sorted {
            if $0.value != $1.value { return $0.value > $1.value }
            return $0.key < $1.key
        }
        entries = Dictionary(uniqueKeysWithValues: sorted.prefix(Self.limits.count).map { ($0.key, $0.value) })
    }

    mutating func mark(_ id: String, now: Date, knownIDs: Set<String>) {
        guard knownIDs.contains(id), !id.isEmpty, id.utf8.count <= 128 else { return }
        entries[id] = now
        prune(now: now, knownIDs: knownIDs)
    }

    var ids: Set<String> { Set(entries.keys) }
}
