import Foundation

/// Local, versioned backup of inventory, locations and optionally history.
/// Dates are Foundation JSON deferred-to-Date numbers (seconds from 2001-01-01
/// UTC), preserving the full stored Date value. UUIDs and raw enum values
/// are strings; unknown/absent optional fields stay absent.
/// Settings, provider credentials and barcode lookup/cache files are excluded.
struct LocalArchive: Codable, Equatable, Sendable {
    static let currentVersion = 1
    var schemaVersion = currentVersion
    var exportedAt: Date
    var units: [LocalArchiveUnit]
    var compartments: [LocalArchiveCompartment]
    var activeItems: [LocalArchiveItem]
    /// Nil means history was not selected; [] means selected but empty.
    var history: [LocalArchiveHistory]?
}

struct LocalArchiveUnit: Codable, Equatable, Sendable {
    var id: UUID
    var name: String
    var kindRaw: String
    var createdAt: Date
    var modifiedAt: Date
    var sortIndex: Int
    var layoutVersion: Int
}

struct LocalArchiveCompartment: Codable, Equatable, Sendable {
    var id: UUID
    var name: String
    var kindRaw: String
    var createdAt: Date
    var modifiedAt: Date
    var sortIndex: Int
    var normalizedX: Double
    var normalizedY: Double
    var normalizedWidth: Double
    var normalizedHeight: Double
    var temperatureZone: String?
    var storageUnitID: UUID?
}

struct LocalArchiveItem: Codable, Equatable, Sendable {
    var id: UUID
    var genericName: String
    var normalizedCategoryID: String
    var brand: String?
    var barcode: String?
    var iconID: String
    var storageUnitID: UUID?
    var compartmentID: UUID?
    var placementOrder: Double
    var addedAt: Date
    var frozenAt: Date?
    var printedDate: Date?
    var printedDateKindRaw: String?
    var openedAt: Date?
    var manualRecommendationDate: Date?
    var computedRecommendationDate: Date?
    var recommendationBasisRaw: String
    var recommendationClassificationRaw: String
    var recommendationConfidenceRaw: String
    var calculationVersion: Int
    var ruleID: String?
    var needsReview: Bool
    var modifiedAt: Date
    var quantityKindRaw: String?
    var quantityValue: Decimal?
    var quantityUnitRaw: String?
    var remainingFraction: Decimal?
    var packageAmountText: String?
    var notes: String?
    var sourceProductName: String?
}

struct LocalArchiveHistory: Codable, Equatable, Sendable {
    var id: UUID
    var sourceFoodItemID: UUID
    var genericNameSnapshot: String
    var normalizedCategoryIDSnapshot: String
    var brandSnapshot: String?
    var storageKindRaw: String
    var storageUnitNameSnapshot: String
    var compartmentNameSnapshot: String?
    var addedAtSnapshot: Date
    var printedDateSnapshot: Date?
    var printedDateKindRawSnapshot: String?
    var recommendationDateSnapshot: Date?
    var recommendationBasisRawSnapshot: String
    var openedAtSnapshot: Date?
    var frozenAtSnapshot: Date?
    var manualRecommendationDateSnapshot: Date?
    var removedAt: Date
    var removalReasonRaw: String
    var quantityKindRawSnapshot: String?
    var quantityValueSnapshot: Decimal?
    var wasPastRecommendation: Bool
    var undoToken: UUID?
}

struct LocalArchiveSummary: Equatable, Sendable {
    let exportedAt: Date
    let units: Int
    let compartments: Int
    let activeItems: Int
    let historyEvents: Int
    let includesHistory: Bool
}

/// Value snapshot of the validated file, not a path that could change between
/// preview and confirmation. The initializer is restricted to the codec.
struct LocalArchivePreview: Sendable {
    let archive: LocalArchive
    let summary: LocalArchiveSummary

    fileprivate init(archive: LocalArchive) {
        self.archive = archive
        summary = LocalArchiveSummary(
            exportedAt: archive.exportedAt,
            units: archive.units.count,
            compartments: archive.compartments.count,
            activeItems: archive.activeItems.count,
            historyEvents: archive.history?.count ?? 0,
            includesHistory: archive.history != nil
        )
    }
}

enum LocalArchiveDecision: Sendable {
    case cancel
    case restoreIntoEmptyStore
}

enum LocalArchiveError: Error, LocalizedError, Equatable {
    case fileTooLarge
    case tooManyRecords
    case invalidFormat
    case unsupportedVersion(Int)
    case invalidRecord(String)
    case duplicate(String)
    case targetNotEmpty
    case unsavedChanges
    case writeFailed

    var errorDescription: String? {
        switch self {
        case .fileTooLarge: "This backup is larger than the 16 MB limit."
        case .tooManyRecords: "This backup contains too many records."
        case .invalidFormat: "This is not a valid Use backup."
        case .unsupportedVersion(let version): "Backup format version \(version) is not supported."
        case .invalidRecord(let field): "The backup contains invalid \(field). Nothing was imported."
        case .duplicate(let field): "The backup contains duplicate \(field). Nothing was imported."
        case .targetNotEmpty: "Restore requires empty inventory, storage and history. Nothing was changed."
        case .unsavedChanges: "Finish existing edits before restoring or exporting."
        case .writeFailed: "Restore could not be saved. Nothing was imported."
        }
    }
}

enum LocalArchiveCodec {
    static let maximumFileBytes = 16 * 1024 * 1024
    static let maximumRecords = 100_000

    static func encode(_ archive: LocalArchive) throws -> Data {
        try validate(archive)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .deferredToDate
        let data = try encoder.encode(archive)
        guard data.count <= maximumFileBytes else { throw LocalArchiveError.fileTooLarge }
        return data
    }

    static func preview(_ data: Data) throws -> LocalArchivePreview {
        guard data.count <= maximumFileBytes else { throw LocalArchiveError.fileTooLarge }
        // The format is UTF-8 JSON. Reject other encodings before the
        // byte-level key scanner so UTF-16 cannot hide duplicate fields.
        guard !data.contains(0), String(data: data, encoding: .utf8) != nil else {
            throw LocalArchiveError.invalidFormat
        }
        do {
            try rejectDuplicateKeysAndExcessiveDepth(data)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .deferredToDate
            struct Header: Decodable { let schemaVersion: Int }
            let version = try decoder.decode(Header.self, from: data).schemaVersion
            guard version == LocalArchive.currentVersion else {
                throw LocalArchiveError.unsupportedVersion(version)
            }
            try checkShape(data)
            let archive = try decoder.decode(LocalArchive.self, from: data)
            try validate(archive)
            return LocalArchivePreview(archive: archive)
        } catch let error as LocalArchiveError {
            throw error
        } catch {
            // Do not leak file contents or names in validation errors.
            throw LocalArchiveError.invalidFormat
        }
    }

    static func validate(_ archive: LocalArchive) throws {
        guard archive.schemaVersion == LocalArchive.currentVersion else {
            throw LocalArchiveError.unsupportedVersion(archive.schemaVersion)
        }
        let history = archive.history ?? []
        guard archive.units.count + archive.compartments.count + archive.activeItems.count + history.count <= maximumRecords else {
            throw LocalArchiveError.tooManyRecords
        }
        try validDates([archive.exportedAt])
        try unique(archive.units.map(\.id), kind: "storage IDs")
        try unique(archive.compartments.map(\.id), kind: "compartment IDs")
        try unique(archive.activeItems.map(\.id), kind: "active item IDs")
        try unique(history.map(\.id), kind: "history IDs")
        try unique(history.map(\.sourceFoodItemID), kind: "history source IDs")
        try unique(history.compactMap(\.undoToken), kind: "undo tokens")

        let units = Set(archive.units.map(\.id))
        let compartments = Dictionary(uniqueKeysWithValues: archive.compartments.map { ($0.id, $0) })
        let active = Set(archive.activeItems.map(\.id))
        guard active.isDisjoint(with: history.map(\.sourceFoodItemID)) else {
            throw LocalArchiveError.invalidRecord("active/history identity conflict")
        }
        for unit in archive.units {
            try validStrings([unit.name], requireNonempty: true)
            try validDates([unit.createdAt, unit.modifiedAt])
            guard StorageKind(rawValue: unit.kindRaw) != nil,
                  unit.sortIndex >= 0, unit.layoutVersion >= 0 else {
                throw LocalArchiveError.invalidRecord("storage metadata")
            }
        }
        for zone in archive.compartments {
            try validStrings([zone.name], requireNonempty: true)
            try validStrings([zone.temperatureZone])
            try validDates([zone.createdAt, zone.modifiedAt])
            guard let parentID = zone.storageUnitID, units.contains(parentID),
                  CompartmentKind(rawValue: zone.kindRaw) != nil, zone.sortIndex >= 0 else {
                throw LocalArchiveError.invalidRecord("compartment relationship or metadata")
            }
            let x = zone.normalizedX, y = zone.normalizedY
            let w = zone.normalizedWidth, h = zone.normalizedHeight
            guard [x, y, w, h].allSatisfy(\.isFinite),
                  x >= 0, y >= 0, w > 0, h > 0,
                  x + w <= 1.000001, y + h <= 1.000001 else {
                throw LocalArchiveError.invalidRecord("compartment geometry")
            }
        }
        for item in archive.activeItems {
            try validStrings([item.genericName, item.normalizedCategoryID, item.iconID], requireNonempty: true)
            try validStrings([item.brand, item.barcode, item.ruleID, item.quantityUnitRaw,
                              item.packageAmountText, item.notes, item.sourceProductName])
            try validDates([item.addedAt, item.modifiedAt, item.frozenAt, item.printedDate,
                            item.openedAt, item.manualRecommendationDate, item.computedRecommendationDate])
            if let unit = item.storageUnitID, !units.contains(unit) {
                throw LocalArchiveError.invalidRecord("item storage relationship")
            }
            if let zone = item.compartmentID {
                guard let comp = compartments[zone], let parent = item.storageUnitID,
                      comp.storageUnitID == parent else {
                    throw LocalArchiveError.invalidRecord("item compartment relationship")
                }
            }
            guard item.placementOrder.isFinite, item.placementOrder >= 0,
                  item.calculationVersion >= 0,
                  RecommendationBasis(rawValue: item.recommendationBasisRaw) != nil,
                  RecommendationClassification(rawValue: item.recommendationClassificationRaw) != nil,
                  RecommendationConfidence(rawValue: item.recommendationConfidenceRaw) != nil,
                  validOptionalRaw(item.printedDateKindRaw, as: PrintedDateKind.self) else {
                throw LocalArchiveError.invalidRecord("item date or recommendation metadata")
            }
            try validQuantity(kind: item.quantityKindRaw, value: item.quantityValue)
            if let fraction = item.remainingFraction {
                guard !fraction.isNaN, fraction >= 0, fraction <= 1 else {
                    throw LocalArchiveError.invalidRecord("remaining quantity fraction")
                }
            }
        }
        for event in history {
            try validStrings([event.genericNameSnapshot, event.normalizedCategoryIDSnapshot], requireNonempty: true)
            // Removed items may have had a nil storage relationship; that
            // legacy snapshot records an empty unit name instead of a UUID.
            try validStrings([event.brandSnapshot, event.compartmentNameSnapshot, event.storageUnitNameSnapshot])
            try validDates([event.addedAtSnapshot, event.printedDateSnapshot, event.openedAtSnapshot,
                            event.frozenAtSnapshot, event.manualRecommendationDateSnapshot,
                            event.recommendationDateSnapshot, event.removedAt])
            guard StorageKind(rawValue: event.storageKindRaw) != nil,
                  RemovalReason(rawValue: event.removalReasonRaw) != nil,
                  RecommendationBasis(rawValue: event.recommendationBasisRawSnapshot) != nil,
                  validOptionalRaw(event.printedDateKindRawSnapshot, as: PrintedDateKind.self) else {
                throw LocalArchiveError.invalidRecord("history metadata")
            }
            try validQuantity(kind: event.quantityKindRawSnapshot, value: event.quantityValueSnapshot)
        }
    }

    private static func validOptionalRaw<T: RawRepresentable>(_ raw: String?, as type: T.Type) -> Bool where T.RawValue == String {
        guard let raw else { return true }
        return T(rawValue: raw) != nil
    }

    private static func validQuantity(kind: String?, value: Decimal?) throws {
        guard (kind == nil) == (value == nil),
              validOptionalRaw(kind, as: QuantityKind.self) else {
            throw LocalArchiveError.invalidRecord("quantity")
        }
        if let value, value.isNaN || value <= 0 {
            throw LocalArchiveError.invalidRecord("quantity")
        }
    }

    private static func validStrings(_ values: [String?], requireNonempty: Bool = false) throws {
        for value in values.compactMap({ $0 }) {
            guard value.utf8.count <= 65_536,
                  !value.contains("\u{0}"),
                  !requireNonempty || !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                throw LocalArchiveError.invalidRecord("text fields")
            }
        }
    }

    private static func validDates(_ values: [Date?]) throws {
        // Bound calendar conversion to years 0001..9999; historical, future,
        // manual and confirmed printed dates may otherwise be valid.
        for value in values.compactMap({ $0 }) {
            let time = value.timeIntervalSince1970
            guard time.isFinite, time >= -62_135_596_800, time < 253_402_300_800 else {
                throw LocalArchiveError.invalidRecord("dates")
            }
        }
    }

    private static func unique<T: Hashable>(_ values: [T], kind: String) throws {
        guard Set(values).count == values.count else { throw LocalArchiveError.duplicate(kind) }
    }

    // Reject unexpected fields, rather than silently dropping an extension
    // introduced by a future or malformed producer under the same schema.
    private static func checkShape(_ data: Data) throws {
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              Set(root.keys).isSubset(of: ["schemaVersion", "exportedAt", "units", "compartments", "activeItems", "history"]) else {
            throw LocalArchiveError.invalidFormat
        }
        func records(_ key: String, allowed: Set<String>, optional: Bool = false) throws {
            if optional, root[key] == nil || root[key] is NSNull { return }
            guard let rows = root[key] as? [[String: Any]], rows.count <= maximumRecords,
                  rows.allSatisfy({ Set($0.keys).isSubset(of: allowed) }) else {
                throw LocalArchiveError.invalidFormat
            }
        }
        try records("units", allowed: unitKeys)
        try records("compartments", allowed: compartmentKeys)
        try records("activeItems", allowed: itemKeys)
        try records("history", allowed: historyKeys, optional: true)
    }

    /// JSONDecoder may silently accept repeated object keys. Scan structural
    /// strings before decoding, unescaping keys using JSONDecoder so escaped
    /// duplicates cannot override a value. The real parser validates syntax.
    private static func rejectDuplicateKeysAndExcessiveDepth(_ data: Data) throws {
        struct Frame { var object: Bool; var keys: Set<String> = [] }
        let bytes = [UInt8](data)
        var frames: [Frame] = []
        var i = 0
        while i < bytes.count {
            switch bytes[i] {
            case 123, 91: // { [
                frames.append(Frame(object: bytes[i] == 123))
                guard frames.count <= 32 else { throw LocalArchiveError.invalidFormat }
                i += 1
            case 125, 93: // } ]
                guard !frames.isEmpty else { throw LocalArchiveError.invalidFormat }
                frames.removeLast()
                i += 1
            case 34: // string; ignore braces and brackets in quoted values
                let start = i
                i += 1
                while i < bytes.count, bytes[i] != 34 {
                    if bytes[i] == 92 { i += 1 }
                    i += 1
                }
                guard i < bytes.count else { throw LocalArchiveError.invalidFormat }
                i += 1
                if frames.last?.object == true {
                    var next = i
                    while next < bytes.count, [9, 10, 13, 32].contains(bytes[next]) { next += 1 }
                    if next < bytes.count, bytes[next] == 58 {
                        let key = try JSONDecoder().decode(String.self, from: Data(bytes[start..<i]))
                        guard frames[frames.count - 1].keys.insert(key).inserted else {
                            throw LocalArchiveError.duplicate("JSON fields")
                        }
                    }
                }
            default:
                i += 1
            }
        }
        guard frames.isEmpty else { throw LocalArchiveError.invalidFormat }
    }

    private static let unitKeys: Set<String> = [
        "id",
        "name",
        "kindRaw",
        "createdAt",
        "modifiedAt",
        "sortIndex",
        "layoutVersion"
    ]

    private static let compartmentKeys: Set<String> = [
        "id",
        "name",
        "kindRaw",
        "createdAt",
        "modifiedAt",
        "sortIndex",
        "normalizedX",
        "normalizedY",
        "normalizedWidth",
        "normalizedHeight",
        "temperatureZone",
        "storageUnitID"
    ]

    private static let itemKeys: Set<String> = [
        "id",
        "genericName",
        "normalizedCategoryID",
        "brand",
        "barcode",
        "iconID",
        "storageUnitID",
        "compartmentID",
        "placementOrder",
        "addedAt",
        "frozenAt",
        "printedDate",
        "printedDateKindRaw",
        "openedAt",
        "manualRecommendationDate",
        "computedRecommendationDate",
        "recommendationBasisRaw",
        "recommendationClassificationRaw",
        "recommendationConfidenceRaw",
        "calculationVersion",
        "ruleID",
        "needsReview",
        "modifiedAt",
        "quantityKindRaw",
        "quantityValue",
        "quantityUnitRaw",
        "remainingFraction",
        "packageAmountText",
        "notes",
        "sourceProductName"
    ]

    private static let historyKeys: Set<String> = [
        "id",
        "sourceFoodItemID",
        "genericNameSnapshot",
        "normalizedCategoryIDSnapshot",
        "brandSnapshot",
        "storageKindRaw",
        "storageUnitNameSnapshot",
        "compartmentNameSnapshot",
        "addedAtSnapshot",
        "printedDateSnapshot",
        "printedDateKindRawSnapshot",
        "recommendationDateSnapshot",
        "recommendationBasisRawSnapshot",
        "openedAtSnapshot",
        "frozenAtSnapshot",
        "manualRecommendationDateSnapshot",
        "removedAt",
        "removalReasonRaw",
        "quantityKindRawSnapshot",
        "quantityValueSnapshot",
        "wasPastRecommendation",
        "undoToken"
    ]
}
