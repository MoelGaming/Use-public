import Foundation
import Testing
@testable import Use

/// Deterministic state machine tests: suspend at the async boundary, then
/// resolve explicitly. No real camera, provider, persistence, or delays.
@MainActor
struct ScanStateRaceTests {
    private let now = Date(timeIntervalSince1970: 1_754_000_000)
    private let calendar = Calendar(identifier: .gregorian)

    private func scan(_ code: String) -> ScannedBarcode {
        ScannedBarcode(payload: code, symbology: "ean13", timestamp: now)
    }

    private func makeModel(
        scanner: (any BarcodeScanning)? = nil,
        lookup: any ProductLookupResolving
    ) -> ScanFlowModel {
        ScanFlowModel(scanner: scanner ?? AuthorizedScanner(), lookup: lookup,
                      parser: DateTextParser(calendar: calendar), clock: RaceClock(value: now))
    }

    @Test func latePermissionAfterCancelCannotRestartScan() async {
        let scanner = SuspendedScanner()
        let model = makeModel(scanner: scanner, lookup: ImmediateLookup(result: .notFound))
        let begin = Task { await model.begin() }
        await scanner.waitUntilRequested()
        #expect(model.step == .requestingPermission)
        model.cancel()
        scanner.complete(.authorized)
        await begin.value
        #expect(model.step == .done)
        #expect(model.outcome == nil)
        model.handleScannedBarcode(scan("111"))
        #expect(model.barcode == nil)
    }

    @Test func firstBarcodeWinsAndOnlyOneLookupStarts() async {
        let lookup = SuspendedLookup()
        let model = makeModel(lookup: lookup)
        await model.begin()
        model.handleScannedBarcode(scan("111"))
        let first = Task { await model.resolveNow() }
        await lookup.waitUntilRequested()
        model.handleScannedBarcode(scan("222"))
        await model.resolveNow()
        #expect(lookup.codes == ["111"])
        #expect(model.barcode?.payload == "111")
        lookup.complete(.found(product("Milk")))
        await first.value
        #expect(model.step == .dateScan)
        model.handleScannedBarcode(scan("333"))
        model.skipDate()
        #expect(model.outcome?.barcode == "111")
        #expect(model.outcome?.genericName == "Milk")
        // Duplicate actions cannot change the completed outcome.
        model.skipDate()
        model.confirmDate(now, kind: .useBy, yearWasInferred: false, sourceText: nil)
        #expect(model.outcome?.dateChoice == nil)
    }

    @Test func lateLookupAfterCancelCannotMutateOldOrNewFlow() async {
        let lookup = SuspendedLookup()
        let old = makeModel(lookup: lookup)
        await old.begin()
        old.handleScannedBarcode(scan("111"))
        let resolving = Task { await old.resolveNow() }
        await lookup.waitUntilRequested()
        old.cancel()
        resolving.cancel()

        let replacement = makeModel(lookup: ImmediateLookup(result: .found(product("Eggs"))))
        await replacement.begin()
        replacement.handleScannedBarcode(scan("222"))
        await replacement.resolveNow()
        replacement.skipDate()
        lookup.complete(.found(product("Milk")))
        await resolving.value

        #expect(old.step == .done)
        #expect(old.product == nil)
        #expect(old.outcome == nil)
        #expect(replacement.outcome?.barcode == "222")
        #expect(replacement.outcome?.genericName == "Eggs")
    }

    @Test func cancelledTaskAloneDoesNotPublishLookupResult() async {
        let lookup = SuspendedLookup()
        let model = makeModel(lookup: lookup)
        await model.begin()
        model.handleScannedBarcode(scan("111"))
        let resolving = Task { await model.resolveNow() }
        await lookup.waitUntilRequested()
        resolving.cancel()
        lookup.complete(.found(product("Milk")))
        await resolving.value
        #expect(model.step == .resolving)
        #expect(model.product == nil)
        #expect(model.outcome == nil)
        model.cancel()
    }

    @Test func manualProviderFallbackRequiresExplicitClassification() async {
        let model = makeModel(lookup: ImmediateLookup(result: .providerUnavailable("Offline")))
        await model.begin()
        model.handleScannedBarcode(scan("111"))
        await model.resolveNow()
        #expect(model.step == .providerFailure)
        model.skipDate()
        #expect(model.outcome == nil)
        model.classifyManually()
        #expect(model.step == .unknownBarcode)
        model.skipDate()
        #expect(model.outcome == nil)
        model.classifyUnknown(genericName: "Rice", categoryID: "unknown", brand: nil)
        #expect(model.step == .dateScan)
        model.skipDate()
        #expect(model.outcome?.genericName == "Rice")
        #expect(model.outcome?.barcode == "111")
    }

    @Test func oldDateSessionCannotPopulateNewCameraStep() async throws {
        let model = makeModel(lookup: ImmediateLookup(result: .found(product("Milk"))))
        await model.begin()
        model.handleScannedBarcode(scan("111"))
        await model.resolveNow()
        let oldSession = model.dateScanID
        model.handleRecognizedTexts(["Use by 31.08.2026"], sessionID: oldSession)
        let initialCandidates = model.dateCandidates
        let candidate = try #require(initialCandidates.first)
        model.selectCandidate(candidate)
        model.handleRecognizedTexts(["Use by 01.09.2026"], sessionID: oldSession)
        #expect(model.dateCandidates == initialCandidates)
        model.backToDateScan()
        #expect(model.dateScanID != oldSession)
        #expect(model.dateCandidates.isEmpty)
        model.handleRecognizedTexts(["Use by 01.09.2026"], sessionID: oldSession)
        #expect(model.dateCandidates.isEmpty)
        model.selectCandidate(candidate)
        #expect(model.step == .dateScan)
        model.handleRecognizedTexts(["Use by 01.09.2026"], sessionID: model.dateScanID)
        #expect(!model.dateCandidates.isEmpty)
    }

    @Test func barcodeCameraFailureStopsScanAndIgnoresLateBarcode() async {
        let model = makeModel(lookup: ImmediateLookup(result: .notFound))
        await model.begin()
        model.barcodeCameraUnavailable()
        #expect(model.step == .cameraUnavailable)
        model.handleScannedBarcode(scan("111"))
        await model.resolveNow()
        #expect(model.outcome == nil)
        #expect(model.barcode == nil)
        model.cancel()
        model.barcodeCameraUnavailable()
        #expect(model.step == .done)
    }

    @Test func lateBarcodeCameraFailureDoesNotInterruptProductResolution() async {
        let model = makeModel(lookup: ImmediateLookup(result: .found(product("Milk"))))
        await model.begin()
        model.handleScannedBarcode(scan("111"))
        model.barcodeCameraUnavailable()
        #expect(model.step == .resolving)
        await model.resolveNow()
        model.barcodeCameraUnavailable()
        #expect(model.step == .dateScan)
        #expect(model.product?.genericName == "Milk")
    }

    @Test func failedDateCameraAllowsManualDateWithoutRestartingCamera() async {
        let model = makeModel(lookup: ImmediateLookup(result: .found(product("Milk"))))
        await model.begin()
        model.handleScannedBarcode(scan("111"))
        await model.resolveNow()
        let session = model.dateScanID
        model.handleRecognizedTexts(["Use by 31.08.2026"], sessionID: session)
        model.dateCameraUnavailable(sessionID: session)
        #expect(model.step == .dateCameraUnavailable)
        #expect(model.dateCandidates.isEmpty)
        #expect(model.dateScanID != session)
        model.handleRecognizedTexts(["Use by 01.09.2026"], sessionID: session)
        #expect(model.dateCandidates.isEmpty)
        #expect(model.outcome == nil)
        model.openManualDate()
        #expect(model.step == .confirmDate(nil))
        model.backToDateScan()
        #expect(model.step == .dateCameraUnavailable)
        model.openManualDate()
        model.confirmDate(now, kind: .useBy, yearWasInferred: false, sourceText: nil)
        #expect(model.outcome?.barcode == "111")
        #expect(model.outcome?.genericName == "Milk")
        #expect(model.outcome?.dateChoice == .manual(date: now, kind: .useBy))
    }

    @Test func staleDateCameraErrorCannotEndNewScanAndSkipPreservesProduct() async {
        let model = makeModel(lookup: ImmediateLookup(result: .found(product("Eggs"))))
        await model.begin()
        model.handleScannedBarcode(scan("222"))
        await model.resolveNow()
        let oldSession = model.dateScanID
        model.openManualDate()
        model.dateCameraUnavailable(sessionID: oldSession)
        #expect(model.step == .confirmDate(nil))
        model.backToDateScan()
        let currentSession = model.dateScanID
        model.dateCameraUnavailable(sessionID: oldSession)
        #expect(model.step == .dateScan)
        model.dateCameraUnavailable(sessionID: currentSession)
        #expect(model.step == .dateCameraUnavailable)
        model.skipDate()
        #expect(model.outcome?.genericName == "Eggs")
        #expect(model.outcome?.dateChoice == nil)
        model.dateCameraUnavailable(sessionID: currentSession)
        #expect(model.step == .done)
    }

    private func product(_ name: String) -> ProductLookupResult {
        ProductLookupResult(genericName: name, normalizedCategoryID: "unknown",
                            brand: nil, packageAmountText: nil, thumbnailURLString: nil,
                            source: .provider)
    }
}

private struct RaceClock: AppClock {
    let value: Date
    func now() -> Date { value }
}

@MainActor
private struct AuthorizedScanner: BarcodeScanning {
    var isSupported: Bool { true }
    var authorization: CameraAuthorizationStatus { .authorized }
    func requestAuthorization() async -> CameraAuthorizationStatus { .authorized }
}

@MainActor
private final class SuspendedScanner: BarcodeScanning {
    var isSupported: Bool { true }
    var authorization: CameraAuthorizationStatus { .notDetermined }
    private var pending: CheckedContinuation<CameraAuthorizationStatus, Never>?
    private var requested: CheckedContinuation<Void, Never>?

    func requestAuthorization() async -> CameraAuthorizationStatus {
        await withCheckedContinuation { continuation in
            pending = continuation
            requested?.resume()
            requested = nil
        }
    }

    func waitUntilRequested() async {
        guard pending == nil else { return }
        await withCheckedContinuation { requested = $0 }
    }

    func complete(_ status: CameraAuthorizationStatus) {
        let continuation = pending
        pending = nil
        continuation?.resume(returning: status)
    }
}

@MainActor
private struct ImmediateLookup: ProductLookupResolving {
    let result: ProductLookupOutcome
    func resolve(barcode: String) async -> ProductLookupOutcome { result }
}

@MainActor
private final class SuspendedLookup: ProductLookupResolving {
    private(set) var codes: [String] = []
    private var pending: CheckedContinuation<ProductLookupOutcome, Never>?
    private var requested: CheckedContinuation<Void, Never>?

    func resolve(barcode: String) async -> ProductLookupOutcome {
        codes.append(barcode)
        return await withCheckedContinuation { continuation in
            if pending != nil {
                // Unexpected duplicate is reported through codes; do not hang
                // the test or overwrite the first outstanding request.
                continuation.resume(returning: .notFound)
                return
            }
            pending = continuation
            requested?.resume()
            requested = nil
        }
    }

    func waitUntilRequested() async {
        guard pending == nil else { return }
        await withCheckedContinuation { requested = $0 }
    }

    func complete(_ result: ProductLookupOutcome) {
        let continuation = pending
        pending = nil
        continuation?.resume(returning: result)
    }
}
