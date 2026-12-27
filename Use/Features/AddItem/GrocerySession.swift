import Foundation

/// UserDefaults stores only destination identifiers, never food or scan data.
struct GroceryDestination: Codable, Hashable, Identifiable {
    let unitID: UUID
    let compartmentID: UUID?
    var id: Self { self }
}

struct GroceryRecentDestinations: Equatable {
    static let defaultsKey = "groceryRecentDestinations.v1"
    static let limit = 5
    private(set) var destinations: [GroceryDestination] = []

    init(data: Data? = nil) {
        guard let data, data.count <= 4096,
              let decoded = try? JSONDecoder().decode([GroceryDestination].self, from: data)
        else { return }
        for destination in decoded where !destinations.contains(destination) {
            destinations.append(destination)
            if destinations.count == Self.limit { break }
        }
    }

    /// Call only after a committed add, not on selection or cancellation.
    mutating func recordCommitted(_ destination: GroceryDestination) {
        destinations.removeAll { $0 == destination }
        destinations.insert(destination, at: 0)
        destinations = Array(destinations.prefix(Self.limit))
    }

    func valid(among available: Set<GroceryDestination>) -> [GroceryDestination] {
        destinations.filter { available.contains($0) }
    }

    func encoded() throws -> Data {
        try JSONEncoder().encode(destinations)
    }
}

/// In-memory proof of the exact last add, not an arbitrary delete request.
/// All fields are compared before undo, in addition to the model identity and
/// timestamps. The ordered typed values avoid lossy string fingerprints.
struct GroceryAddReceipt: Equatable {
    enum Field: Equatable {
        case text(String?)
        case date(Date?)
        case decimal(Decimal?)
        case integer(Int)
        case boolean(Bool)
        case rank(Double)
    }

    let itemID: UUID
    let name: String
    let destination: GroceryDestination
    let addedAt: Date
    let modifiedAt: Date
    let fields: [Field]
}

struct GrocerySession: Equatable {
    private(set) var addedCount = 0
    private(set) var lastAdd: GroceryAddReceipt?
    private var recordedIDs: Set<UUID> = []

    /// Duplicate callback from the same confirmed draft cannot increment count.
    @discardableResult
    mutating func recordCommittedAdd(_ receipt: GroceryAddReceipt) -> Bool {
        recordCommittedAdd(itemID: receipt.itemID, receipt: receipt)
    }

    /// The count still reflects a successful save if an undo receipt cannot
    /// be created (for example, an unexpected missing location).
    @discardableResult
    mutating func recordCommittedAdd(itemID: UUID, receipt: GroceryAddReceipt?) -> Bool {
        guard recordedIDs.insert(itemID).inserted else { return false }
        addedCount += 1
        lastAdd = receipt?.itemID == itemID ? receipt : nil
        return true
    }

    /// The caller must commit the exact undo before updating session state.
    @discardableResult
    mutating func recordCommittedUndo(_ receipt: GroceryAddReceipt) -> Bool {
        guard lastAdd == receipt, addedCount > 0 else { return false }
        addedCount -= 1
        // Intentionally only the most recent add may be undone.
        lastAdd = nil
        return true
    }
}
