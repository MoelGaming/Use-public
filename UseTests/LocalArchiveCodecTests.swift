import Foundation
import Testing
@testable import Use

@MainActor
struct LocalArchiveCodecTests {
    static func fixture() -> LocalArchive {
        let added = Date(timeIntervalSinceReferenceDate: 820_010_000.123456)
        let edited = added.addingTimeInterval(2_345.987654)
        let printed = added.addingTimeInterval(86_400 * 4)
        let unit = LocalArchiveUnit(
            id: UUID(), name: "Køleskab", kindRaw: "fridge", createdAt: added,
            modifiedAt: edited, sortIndex: 2, layoutVersion: 3
        )
        let zone = LocalArchiveCompartment(
            id: UUID(), name: "Hylde", kindRaw: "shelf", createdAt: added, modifiedAt: edited,
            sortIndex: 1, normalizedX: 0.125, normalizedY: 0.25, normalizedWidth: 0.5,
            normalizedHeight: 0.5, temperatureZone: "cold", storageUnitID: unit.id
        )
        let item = LocalArchiveItem(
            id: UUID(), genericName: "Yoghurt", normalizedCategoryID: "dairy", brand: "Test mærke",
            barcode: "5701234567890", iconID: "dairy", storageUnitID: unit.id, compartmentID: zone.id,
            placementOrder: 1.25, addedAt: added, frozenAt: nil, printedDate: printed,
            printedDateKindRaw: "useBy", openedAt: edited, manualRecommendationDate: printed.addingTimeInterval(-3600),
            computedRecommendationDate: printed, recommendationBasisRaw: "printedUseBy",
            recommendationClassificationRaw: "safety", recommendationConfidenceRaw: "high",
            calculationVersion: 5, ruleID: "test-rule", needsReview: false, modifiedAt: edited,
            quantityKindRaw: "mass", quantityValue: Decimal(string: "12.34567890123456789"),
            quantityUnitRaw: "g", remainingFraction: Decimal(string: "0.375"),
            packageAmountText: "500 g", notes: "A note with Æøå and \"quoted\" {text}.",
            sourceProductName: "Original name"
        )
        let event = LocalArchiveHistory(
            id: UUID(), sourceFoodItemID: UUID(), genericNameSnapshot: "Brød",
            normalizedCategoryIDSnapshot: "bread", brandSnapshot: nil, storageKindRaw: "freezer",
            storageUnitNameSnapshot: "Former freezer", compartmentNameSnapshot: "Drawer",
            addedAtSnapshot: added, printedDateSnapshot: printed, printedDateKindRawSnapshot: "bestBefore",
            recommendationDateSnapshot: printed, recommendationBasisRawSnapshot: "freezerQualityEstimate",
            openedAtSnapshot: nil, frozenAtSnapshot: added, manualRecommendationDateSnapshot: printed,
            removedAt: edited, removalReasonRaw: "donated", quantityKindRawSnapshot: "count",
            quantityValueSnapshot: 2, wasPastRecommendation: false, undoToken: UUID()
        )
        return LocalArchive(exportedAt: edited, units: [unit], compartments: [zone], activeItems: [item], history: [event])
    }

    @Test func roundTripPreservesAllStoredFieldsAndTimestamp() throws {
        let archive = Self.fixture()
        let data = try LocalArchiveCodec.encode(archive)
        let preview = try LocalArchiveCodec.preview(data)
        #expect(preview.archive == archive)
        #expect(preview.summary == LocalArchiveSummary(
            exportedAt: archive.exportedAt, units: 1, compartments: 1, activeItems: 1,
            historyEvents: 1, includesHistory: true
        ))
        let json = String(decoding: data, as: UTF8.self)
        #expect(!json.contains("barcodeCache"))
        #expect(!json.contains("providerCredentials"))
        #expect(!json.contains("onlineProductLookupEnabled"))
    }

    @Test func omittedHistoryIsDistinctFromSelectedEmptyHistory() throws {
        var archive = Self.fixture()
        archive.history = nil
        let absent = try LocalArchiveCodec.preview(LocalArchiveCodec.encode(archive))
        #expect(absent.archive.history == nil)
        #expect(!absent.summary.includesHistory)
        archive.history = []
        let present = try LocalArchiveCodec.preview(LocalArchiveCodec.encode(archive))
        #expect(present.archive.history == [])
        #expect(present.summary.includesHistory)
    }

    @Test func unknownVersionAndLegacyUnversionedFailClosed() throws {
        var archive = Self.fixture()
        archive.schemaVersion = 2
        #expect(throws: LocalArchiveError.unsupportedVersion(2)) { try LocalArchiveCodec.encode(archive) }
        #expect(throws: LocalArchiveError.unsupportedVersion(2)) {
            try LocalArchiveCodec.preview(Data(#"{"schemaVersion":2}"#.utf8))
        }
        #expect(throws: LocalArchiveError.invalidFormat) {
            try LocalArchiveCodec.preview(Data(#"{"items":[]}"#.utf8))
        }
    }

    @Test func rejectsUnexpectedFieldsAndEscapedDuplicateJSONKeys() throws {
        let source = try LocalArchiveCodec.encode(Self.fixture())
        var object = try #require(JSONSerialization.jsonObject(with: source) as? [String: Any])
        object["unexpected"] = "would otherwise be discarded"
        #expect(throws: LocalArchiveError.invalidFormat) {
            try LocalArchiveCodec.preview(JSONSerialization.data(withJSONObject: object))
        }
        let duplicate = Data(#"{"schemaVersion":1,"schema\u0056ersion":1}"#.utf8)
        #expect(throws: LocalArchiveError.duplicate("JSON fields")) { try LocalArchiveCodec.preview(duplicate) }
    }

    @Test func rejectsDuplicateIDsAndAmbiguousHistory() throws {
        var a = Self.fixture()
        a.units.append(a.units[0])
        #expect(throws: LocalArchiveError.duplicate("storage IDs")) { try LocalArchiveCodec.encode(a) }
        a = Self.fixture()
        a.activeItems.append(a.activeItems[0])
        #expect(throws: LocalArchiveError.duplicate("active item IDs")) { try LocalArchiveCodec.encode(a) }
        a = Self.fixture()
        a.history?[0].sourceFoodItemID = a.activeItems[0].id
        #expect(throws: LocalArchiveError.invalidRecord("active/history identity conflict")) { try LocalArchiveCodec.encode(a) }
    }

    @Test func rejectsDanglingOrCrossUnitRelationshipsButKeepsUnknownLocation() throws {
        var a = Self.fixture()
        a.activeItems[0].storageUnitID = UUID()
        #expect(throws: LocalArchiveError.invalidRecord("item storage relationship")) { try LocalArchiveCodec.encode(a) }
        a = Self.fixture()
        var second = a.units[0]
        second.id = UUID()
        a.units.append(second)
        a.activeItems[0].storageUnitID = second.id
        #expect(throws: LocalArchiveError.invalidRecord("item compartment relationship")) { try LocalArchiveCodec.encode(a) }
        a = Self.fixture()
        a.compartments[0].storageUnitID = nil
        #expect(throws: LocalArchiveError.invalidRecord("compartment relationship or metadata")) { try LocalArchiveCodec.encode(a) }
        a = Self.fixture()
        a.activeItems[0].storageUnitID = nil
        a.activeItems[0].compartmentID = nil
        a.activeItems[0].quantityKindRaw = nil
        a.activeItems[0].quantityValue = nil
        a.activeItems[0].quantityUnitRaw = nil
        a.history?[0].storageUnitNameSnapshot = ""
        let preview = try LocalArchiveCodec.preview(LocalArchiveCodec.encode(a))
        #expect(preview.archive == a)
    }

    @Test func rejectsInvalidGeometryDatesQuantitiesAndRawKinds() throws {
        var a = Self.fixture()
        a.compartments[0].normalizedWidth = 0
        #expect(throws: LocalArchiveError.invalidRecord("compartment geometry")) { try LocalArchiveCodec.encode(a) }
        a = Self.fixture()
        a.activeItems[0].quantityValue = 0
        #expect(throws: LocalArchiveError.invalidRecord("quantity")) { try LocalArchiveCodec.encode(a) }
        a = Self.fixture()
        a.activeItems[0].remainingFraction = 2
        #expect(throws: LocalArchiveError.invalidRecord("remaining quantity fraction")) { try LocalArchiveCodec.encode(a) }
        a = Self.fixture()
        a.activeItems[0].recommendationBasisRaw = "unrecognized"
        #expect(throws: LocalArchiveError.invalidRecord("item date or recommendation metadata")) { try LocalArchiveCodec.encode(a) }
        a = Self.fixture()
        a.exportedAt = Date(timeIntervalSince1970: .infinity)
        #expect(throws: LocalArchiveError.invalidRecord("dates")) { try LocalArchiveCodec.encode(a) }
    }

    @Test func malformedSizeAndExcessiveDepthFailBeforePreview() throws {
        #expect(throws: LocalArchiveError.invalidFormat) {
            try LocalArchiveCodec.preview(Data("{".utf8))
        }
        #expect(throws: LocalArchiveError.fileTooLarge) {
            try LocalArchiveCodec.preview(Data(count: LocalArchiveCodec.maximumFileBytes + 1))
        }
        let utf16 = try #require("{\"schemaVersion\":1}".data(using: .utf16LittleEndian))
        #expect(throws: LocalArchiveError.invalidFormat) {
            try LocalArchiveCodec.preview(utf16)
        }
        let nested = String(repeating: "[", count: 40) + "0" + String(repeating: "]", count: 40)
        #expect(throws: LocalArchiveError.invalidFormat) {
            try LocalArchiveCodec.preview(Data(nested.utf8))
        }
    }
}
