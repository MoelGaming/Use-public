//
//  ScanFlowTests.swift
//  UseTests
//
//  Created by Use project contributors on 06/08/2026.
//

import Foundation
import Testing
@testable import Use

/// ScanFlowModel behavior: provider/cache/unknown resolution, unknown-barcode
/// classification, date confirmation that never auto-accepts, and the final
/// `ScanOutcome` mapping into the Add Item draft.
@MainActor
@Suite(.serialized)
struct ScanFlowTests {
    private let clock = FixedClock()
    private let calendar = Calendar(identifier: .gregorian)
    private var parser: DateTextParser { DateTextParser(calendar: calendar) }

    private func makeModel(provider: (any ProductLookupProvider)? = nil) throws -> ScanFlowModel {
        let harness = try RepositoryHarness()
        let cache = BarcodeCacheRepository(context: harness.context, clock: FixedClock())
        let service = ProductLookupService(cache: cache, provider: provider, onlineEnabled: { true })
        return ScanFlowModel(
            scanner: MockBarcodeScanner(),
            lookup: service,
            parser: parser,
            clock: FixedClock()
        )
    }

    private func scanned(_ payload: String = "5701234567890") -> ScannedBarcode {
        ScannedBarcode(payload: payload, symbology: "ean13", timestamp: clock.now())
    }

    private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day))!
    }

    /// Fails on the first call then succeeds, exercising the retry path.
    private final class FlakyProductLookupProvider: ProductLookupProvider {
        private var calls = 0
        private let success: ProductLookupResult

        init(success: ProductLookupResult = ProductLookupResult(
            genericName: "Yoghurt",
            normalizedCategoryID: "dairy",
            brand: nil,
            packageAmountText: nil,
            thumbnailURLString: nil,
            source: .provider
        )) {
            self.success = success
        }

        func lookup(barcode: String) async throws -> ProductLookupResult? {
            calls += 1
            if calls == 1 {
                throw FailingProductLookupProvider.Unavailable()
            }
            return success
        }
    }

    @Test func providerHitProducesOutcomeWithProviderSource() async throws {
        let model = try makeModel(provider: StubProductLookupProvider(name: "Yoghurt", categoryID: "dairy", brand: "Arla"))
        await model.begin()
        model.handleScannedBarcode(scanned())
        await model.resolveNow()
        #expect(model.step == .dateScan)
        model.skipDate()
        #expect(model.step == .done)

        let outcome = model.outcome
        #expect(outcome?.barcode == "5701234567890")
        #expect(outcome?.genericName == "Yoghurt")
        #expect(outcome?.normalizedCategoryID == "dairy")
        #expect(outcome?.brand == "Arla")
        #expect(outcome?.source == .provider)
        #expect(outcome?.dateChoice == nil)
    }

    @Test func cacheHitOutranksProvider() async throws {
        let harness = try RepositoryHarness()
        let cache = BarcodeCacheRepository(context: harness.context, clock: FixedClock())
        cache.upsertUserCorrection(barcode: "5701234567890", genericName: "My Local", categoryID: "bread")
        let service = ProductLookupService(
            cache: cache,
            provider: StubProductLookupProvider(name: "Remote", categoryID: "meat"),
            onlineEnabled: { true }
        )
        let model = ScanFlowModel(scanner: MockBarcodeScanner(), lookup: service, parser: parser, clock: FixedClock())
        await model.begin()
        model.handleScannedBarcode(scanned())
        await model.resolveNow()
        model.skipDate()
        #expect(model.outcome?.genericName == "My Local")
        #expect(model.outcome?.source == .cache)
    }

    @Test func unknownBarcodeClassifiesManually() async throws {
        let model = try makeModel(provider: nil)
        await model.begin()
        model.handleScannedBarcode(scanned("9990001"))
        await model.resolveNow()
        #expect(model.step == .unknownBarcode)

        model.classifyUnknown(genericName: "My Item", categoryID: "bread", brand: "Baker")
        #expect(model.step == .dateScan)
        model.skipDate()

        let outcome = model.outcome
        #expect(outcome?.genericName == "My Item")
        #expect(outcome?.normalizedCategoryID == "bread")
        #expect(outcome?.brand == "Baker")
        #expect(outcome?.source == .user)
    }

    @Test func providerFailureKeepsManualPathAndRetryRecovers() async throws {
        let model = try makeModel(provider: FlakyProductLookupProvider())
        await model.begin()
        model.handleScannedBarcode(scanned())
        await model.resolveNow()
        #expect(model.step == .providerFailure)
        #expect(model.providerFailureMessage != nil)

        // A retry after the provider recovers continues the flow.
        model.retryProvider()
        await model.resolveNow()
        #expect(model.step == .dateScan)
    }

    @Test func confirmedDateMapsToManualDateChoice() async throws {
        let model = try makeModel(provider: StubProductLookupProvider(name: "Yoghurt", categoryID: "dairy"))
        await model.begin()
        model.handleScannedBarcode(scanned())
        await model.resolveNow()

        let confirmedDate = date(2026, 8, 31)
        model.openManualDate()
        model.confirmDate(confirmedDate, kind: .bestBefore, yearWasInferred: false, sourceText: "Best before 31.08.2026")
        guard case .manual(let confirmed, let kind)? = model.outcome?.dateChoice else {
            Issue.record("Expected a manual date choice")
            return
        }
        #expect(confirmed == confirmedDate)
        #expect(kind == .bestBefore)
    }

    @Test func inferredYearSurfacesToUser() async throws {
        let model = try makeModel(provider: nil)
        await model.begin()
        model.handleScannedBarcode(scanned())
        await model.resolveNow()

        model.classifyUnknown(genericName: "Milk", categoryID: "dairy", brand: nil)
        model.handleRecognizedTexts(["Use by 31.08.26"], sessionID: model.dateScanID)
        #expect(model.dateCandidates.first?.yearWasInferred == true)
        let selected = try #require(model.dateCandidates.first)
        model.selectCandidate(selected)
        guard case .confirmDate(let candidate) = model.step else {
            Issue.record("Expected confirmDate step")
            return
        }
        #expect(candidate?.yearWasInferred == true)
    }

    @Test func unrecognizedTextStaysSuggestionOnly() async throws {
        let model = try makeModel(provider: nil)
        await model.begin()
        model.handleScannedBarcode(scanned())
        await model.resolveNow()

        model.classifyUnknown(genericName: "Milk", categoryID: "dairy", brand: nil)
        model.handleRecognizedTexts(["LOT 123", "Fresh milk"], sessionID: model.dateScanID)
        #expect(model.dateCandidates.isEmpty)
        model.skipDate()
        #expect(model.outcome?.dateChoice == nil)
    }

    @Test func permissionDeniedNeverBlocksManualEntry() async throws {
        let harness = try RepositoryHarness()
        let cache = BarcodeCacheRepository(context: harness.context, clock: FixedClock())
        let model = ScanFlowModel(
            scanner: MockBarcodeScanner(denied: true),
            lookup: ProductLookupService(cache: cache, provider: nil, onlineEnabled: { true }),
            parser: parser,
            clock: FixedClock()
        )
        await model.begin()
        #expect(model.step == .permissionDenied)

        // The model never touches the camera; cancellation is always safe.
        model.cancel()
        #expect(model.outcome == nil)
        #expect(model.step == .done)
    }

    @Test func duplicateScanPayloadIsDebounced() async throws {
        let model = try makeModel(provider: StubProductLookupProvider(name: "Yoghurt", categoryID: "dairy"))
        let first = scanned("5701234567890")
        await model.begin()
        model.handleScannedBarcode(first)
        model.handleScannedBarcode(first)
        await model.resolveNow()
        #expect(model.step == .dateScan)
    }

    @Test func replacingScannedProductCannotInheritDateOrQuantity() {
        let unit = UUID()
        let compartment = UUID()
        let first = ScanOutcome(
            barcode: "111111", genericName: "Yoghurt", normalizedCategoryID: "dairy",
            brand: "Brand A", packageAmountText: "500 g",
            dateChoice: .manual(date: date(2026, 8, 31), kind: .bestBefore), source: .provider
        )
        let next = ScanOutcome(
            barcode: "222222", genericName: "Eggs", normalizedCategoryID: "other",
            brand: nil, packageAmountText: nil, dateChoice: nil, source: .user
        )
        var draft = AddItemDraft.from(first)
        draft.selectedUnitID = unit
        draft.selectedCompartmentID = compartment
        draft.hasQuantity = true
        draft.quantityValue = "500"
        draft.quantityUnit = "g"
        draft.applyScan(next)
        #expect(draft.barcode == next.barcode)
        #expect(draft.genericName == next.genericName)
        #expect(draft.brand.isEmpty)
        #expect(draft.dateMode == .reviewLater)
        #expect(draft.manualKind == .useBy)
        #expect(!draft.hasQuantity)
        #expect(draft.quantityValue.isEmpty)
        #expect(draft.selectedUnitID == unit)
        #expect(draft.selectedCompartmentID == compartment)
    }

    @Test func recentFoodSelectionDetachesScannedIdentity() {
        let outcome = ScanOutcome(
            barcode: "111111", genericName: "Yoghurt", normalizedCategoryID: "dairy",
            brand: "Brand A", packageAmountText: "500 g",
            dateChoice: .manual(date: date(2026, 8, 31), kind: .bestBefore), source: .cache
        )
        var draft = AddItemDraft.from(outcome)
        let unit = UUID()
        draft.selectedUnitID = unit
        draft.hasQuantity = true
        draft.quantityValue = "500"
        draft.applyRecent(RecentFoodSuggestion(
            id: UUID(), genericName: "Rice", categoryID: "grains", lastUsedAt: clock.now(), useCount: 1
        ))
        #expect(draft.genericName == "Rice")
        #expect(draft.categoryID == "grains")
        #expect(draft.barcode == nil)
        #expect(draft.scannedProduct == nil)
        #expect(draft.brand.isEmpty)
        #expect(draft.dateMode == .reviewLater)
        #expect(!draft.hasQuantity)
        #expect(draft.selectedUnitID == unit)
    }
}