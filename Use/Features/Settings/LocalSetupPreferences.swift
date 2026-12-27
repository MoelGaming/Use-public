import Foundation

/// Local preferences only. No account, sync, network or camera permission
/// is required to use the setup guide. Persisted units/items are the source
/// of progress; the flag records an explicit finish or opt-out.
enum LocalSetupPreferences {
    static let completedKey = "useSetupGuideCompleted"
    static let initialsKey = "useLocalProfileInitials"

    static func normalizedInitials(_ value: String) -> String {
        String(value.uppercased().filter { $0.isLetter || $0.isNumber }.prefix(2))
    }

    static func displayInitials(_ value: String) -> String {
        let initials = normalizedInitials(value)
        return initials.isEmpty ? "U" : initials
    }

    static func shouldOfferGuide(completed: Bool, hasItems: Bool) -> Bool {
        !completed && !hasItems
    }
}
