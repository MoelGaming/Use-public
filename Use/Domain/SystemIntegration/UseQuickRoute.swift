import Foundation

/// Untrusted entry points may request navigation only. There are deliberately
/// no save, remove, update, lookup or arbitrary URL actions in this type.
enum UseQuickRoute: Hashable, Sendable {
    case scan
    case manualAdd
    case goingBad
    case item(UUID)
    case scanTo(unitID: UUID, compartmentID: UUID?)
    case groceryMode

    /// A proposed app-specific scheme, not proof of the caller's identity.
    /// The main app must register it separately before use.
    static let scheme = "com.moelgaming.use"

    init?(url: URL) {
        guard url.absoluteString.utf8.count <= 160,
              let parts = URLComponents(url: url, resolvingAgainstBaseURL: false),
              parts.scheme == Self.scheme, parts.percentEncodedHost == "quick",
              parts.user == nil, parts.password == nil, parts.port == nil,
              parts.percentEncodedQuery == nil, parts.percentEncodedFragment == nil,
              !parts.percentEncodedPath.contains("%") else { return nil }

        let segments = parts.percentEncodedPath.split(separator: "/", omittingEmptySubsequences: false)
        guard segments.count >= 3, segments[0].isEmpty, segments[1] == "v1" else { return nil }
        let parameters = Array(segments.dropFirst(3))
        switch segments[2] {
        case "scan" where parameters.isEmpty:
            self = .scan
        case "manual" where parameters.isEmpty:
            self = .manualAdd
        case "going-bad" where parameters.isEmpty:
            self = .goingBad
        case "grocery" where parameters.isEmpty:
            self = .groceryMode
        case "item" where parameters.count == 1:
            guard let itemID = Self.canonicalUUID(parameters[0]) else { return nil }
            self = .item(itemID)
        case "scan-to" where parameters.count == 1 || parameters.count == 2:
            guard let unitID = Self.canonicalUUID(parameters[0]) else { return nil }
            if parameters.count == 2 {
                guard let compartmentID = Self.canonicalUUID(parameters[1]) else { return nil }
                self = .scanTo(unitID: unitID, compartmentID: compartmentID)
            } else {
                self = .scanTo(unitID: unitID, compartmentID: nil)
            }
        default:
            return nil
        }
    }

    var url: URL {
        let path: String
        switch self {
        case .scan: path = "scan"
        case .manualAdd: path = "manual"
        case .goingBad: path = "going-bad"
        case .groceryMode: path = "grocery"
        case .item(let id): path = "item/\(id.uuidString.lowercased())"
        case .scanTo(let unitID, let compartmentID):
            let unitPath = "scan-to/\(unitID.uuidString.lowercased())"
            path = compartmentID.map { "\(unitPath)/\($0.uuidString.lowercased())" } ?? unitPath
        }
        // Every path is a fixed token plus canonical Foundation UUID text.
        return URL(string: "\(Self.scheme)://quick/v1/\(path)")!
    }

    private static func canonicalUUID(_ text: Substring) -> UUID? {
        guard let id = UUID(uuidString: String(text)),
              id.uuidString.lowercased() == text.lowercased() else { return nil }
        return id
    }

    /// Resolve against freshly read IDs only after the main app is active.
    /// Caller must revalidate a selected destination again when saving a draft.
    func resolved(
        availableItemIDs: Set<UUID>,
        availableUnitIDs: Set<UUID>,
        compartmentOwners: [UUID: UUID]
    ) -> UseQuickDestination {
        switch self {
        case .scan: return .scan
        case .manualAdd: return .manualAdd
        case .goingBad: return .goingBad
        case .groceryMode: return .groceryMode
        case .item(let id):
            return availableItemIDs.contains(id) ? .item(id) : .itemUnavailable
        case .scanTo(let unitID, let compartmentID):
            guard availableUnitIDs.contains(unitID) else { return .chooseStorageForScan }
            if let compartmentID, compartmentOwners[compartmentID] != unitID {
                return .chooseStorageForScan
            }
            return .scanTo(unitID: unitID, compartmentID: compartmentID)
        }
    }
}

/// Still only a navigation/prefill proposal; no mutation authority.
enum UseQuickDestination: Equatable, Sendable {
    case scan
    case manualAdd
    case goingBad
    case item(UUID)
    case itemUnavailable
    case scanTo(unitID: UUID, compartmentID: UUID?)
    case chooseStorageForScan
    case groceryMode
}

/// In-memory single pending request plus one active receipt. Does not replace
/// a dirty editor or existing modal. Root owns the actual presentation gate.
struct QuickRouteQueue {
    struct Receipt: Equatable {
        let id: UUID
        let route: UseQuickRoute
    }

    private(set) var pending: UseQuickRoute?
    private(set) var active: Receipt?

    @discardableResult
    mutating func offer(_ route: UseQuickRoute) -> Bool {
        guard pending == nil, active?.route != route else { return false }
        pending = route
        return true
    }

    mutating func take(ifCanPresent canPresent: Bool) -> Receipt? {
        guard canPresent, active == nil, let pending else { return nil }
        let receipt = Receipt(id: UUID(), route: pending)
        self.pending = nil
        active = receipt
        return receipt
    }

    /// A late dismissal belonging to an older presentation cannot clear the
    /// receipt of a newer presentation, even for an identical route.
    mutating func finish(_ receipt: Receipt) {
        guard active?.id == receipt.id else { return }
        active = nil
    }

    mutating func cancelPending() { pending = nil }
}
