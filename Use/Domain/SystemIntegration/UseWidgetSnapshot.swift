import Foundation

/// Read-only, tightly bounded aggregate document. Never serialize inventory
/// records, names, barcodes, locations, dates of individual foods or profile
/// information into a widget container. Sharing is opt-in and disabled by
/// default; app/extension transport and entitlements are separate work.
struct UseWidgetSnapshot: Equatable, Codable, Sendable {
    static let currentVersion = 1
    static let maximumCount = 100_000
    static let maximumBytes = 1_024
    static let maximumLifetime: TimeInterval = 24 * 60 * 60

    let version: Int
    let generatedAt: Date
    let expiresAt: Date
    let itemCount: Int
    let attentionCount: Int

    private init?(
        version: Int,
        generatedAt: Date,
        expiresAt: Date,
        itemCount: Int,
        attentionCount: Int
    ) {
        let lifetime = expiresAt.timeIntervalSince(generatedAt)
        guard version == Self.currentVersion,
              generatedAt.timeIntervalSinceReferenceDate.isFinite,
              expiresAt.timeIntervalSinceReferenceDate.isFinite,
              lifetime > 0, lifetime <= Self.maximumLifetime,
              (0...Self.maximumCount).contains(itemCount),
              (0...itemCount).contains(attentionCount) else { return nil }
        self.version = version
        self.generatedAt = generatedAt
        self.expiresAt = expiresAt
        self.itemCount = itemCount
        self.attentionCount = attentionCount
    }

    /// Counts are computed from the same authoritative local projections as
    /// Home/Going Bad, then supplied by the containing app after a successful
    /// save. Freshness changes at a local day boundary even without mutations.
    static func make(
        homeSummaryEnabled: Bool,
        itemCount: Int,
        attentionCount: Int,
        now: Date,
        calendar: Calendar
    ) -> UseWidgetSnapshot? {
        guard homeSummaryEnabled, now.timeIntervalSinceReferenceDate.isFinite,
              let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) else {
            return nil
        }
        return UseWidgetSnapshot(
            version: Self.currentVersion,
            generatedAt: now,
            expiresAt: min(tomorrow, now.addingTimeInterval(Self.maximumLifetime)),
            itemCount: itemCount,
            attentionCount: attentionCount
        )
    }

    private enum CodingKeys: String, CodingKey, CaseIterable {
        case version, generatedAt, expiresAt, itemCount, attentionCount
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        guard let valid = UseWidgetSnapshot(
            version: try values.decode(Int.self, forKey: .version),
            generatedAt: try values.decode(Date.self, forKey: .generatedAt),
            expiresAt: try values.decode(Date.self, forKey: .expiresAt),
            itemCount: try values.decode(Int.self, forKey: .itemCount),
            attentionCount: try values.decode(Int.self, forKey: .attentionCount)
        ) else {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath,
                                                   debugDescription: "Invalid widget snapshot"))
        }
        self = valid
    }

    /// Transport reader must enforce this byte limit before reading an
    /// external file. Unknown fields are rejected, not passed on to UI.
    static func decode(_ data: Data) -> UseWidgetSnapshot? {
        guard data.count <= Self.maximumBytes,
              let object = try? JSONSerialization.jsonObject(with: data),
              let dictionary = object as? [String: Any],
              Set(dictionary.keys) == Set(CodingKeys.allCases.map(\.rawValue)) else { return nil }
        return try? JSONDecoder().decode(Self.self, from: data)
    }

    /// Lock Screen and other uncertain surfaces never show counts. Home
    /// summary still needs explicit opt-in and the system privacy redaction
    /// check. Stale/future data becomes unavailable rather than falsely fresh.
    func presentation(
        surface: UseWidgetSurface,
        homeSummaryEnabled: Bool,
        privacyRedacted: Bool,
        now: Date
    ) -> UseWidgetPresentation {
        guard surface == .home, homeSummaryEnabled, !privacyRedacted else { return .generic }
        guard now >= generatedAt, now < expiresAt else { return .unavailable }
        return .summary(itemCount: itemCount, attentionCount: attentionCount)
    }
}

enum UseWidgetSurface: Equatable, Sendable {
    case home
    case lockScreenOrUncertain
}

enum UseWidgetPresentation: Equatable, Sendable {
    /// Navigation-only copy; do not reveal whether the inventory has anything.
    case generic
    /// Opted-in Home summary has no current valid local document.
    case unavailable
    case summary(itemCount: Int, attentionCount: Int)
}
