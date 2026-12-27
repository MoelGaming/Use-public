//
//  ScanFlowModel.swift
//  Use
//
//  Created by Use project contributors on 06/08/2026.
//

import Foundation
import Observation

/// Owns the scanning workflow state machine (ARCHITECTURE §9): barcode →
/// resolve product → unknown classification when needed → date OCR or manual
/// date → explicit confirmation → done. OCR output is always a suggestion; the
/// model never saves anything itself.
@MainActor
@Observable
final class ScanFlowModel {
    enum Step: Equatable {
        case ready
        case requestingPermission
        case scanning
        case resolving
        case unknownBarcode
        case dateScan
        case dateCameraUnavailable
        case confirmDate(ParsedDateCandidate?)
        case permissionDenied
        case cameraUnavailable
        case providerFailure
        case done
    }

    private let scanner: any BarcodeScanning
    private let lookup: any ProductLookupResolving
    private let parser: DateTextParser
    private let clock: any AppClock

    private(set) var step: Step = .ready
    private(set) var barcode: ScannedBarcode?
    private(set) var product: ProductLookupResult?
    private(set) var dateConfirmation: ScannedDateConfirmation?
    private(set) var dateCandidates: [ParsedDateCandidate] = []
    private(set) var outcome: ScanOutcome?
    var providerFailureMessage: String?

    private var activeLookupID: UUID?
    private(set) var dateScanID = UUID()
    private var dateCameraFailed = false

    init(
        scanner: any BarcodeScanning,
        lookup: any ProductLookupResolving,
        parser: DateTextParser,
        clock: any AppClock
    ) {
        self.scanner = scanner
        self.lookup = lookup
        self.parser = parser
        self.clock = clock
    }

    // MARK: Lifecycle

    /// Permission gate and camera-capability check. Denial and missing camera
    /// lead to explicit fallback states; manual entry stays reachable.
    func begin() async {
        guard step == .ready, !Task.isCancelled else { return }
        guard scanner.isSupported else {
            step = .cameraUnavailable
            return
        }
        step = .requestingPermission
        let status = scanner.authorization == .notDetermined
            ? await scanner.requestAuthorization()
            : scanner.authorization
        guard step == .requestingPermission, !Task.isCancelled else { return }
        switch status {
        case .authorized:
            step = .scanning
        case .denied, .restricted:
            step = .permissionDenied
        case .notDetermined:
            step = .permissionDenied
        }
    }

    /// Accept only the first barcode in the camera step. Later camera
    /// observations (even with different payloads) cannot replace it.
    func handleScannedBarcode(_ scanned: ScannedBarcode) {
        guard step == .scanning, !scanned.payload.isEmpty else { return }
        barcode = scanned
        step = .resolving
    }

    /// The live barcode camera may fail after permission was granted.
    /// A late callback must not disturb a scan that has already resolved.
    func barcodeCameraUnavailable() {
        guard step == .scanning else { return }
        step = .cameraUnavailable
    }

    func retryProvider() {
        guard step == .providerFailure, barcode != nil else { return }
        providerFailureMessage = nil
        step = .resolving
    }

    /// The view owns the cancellable task for each resolving step. The
    /// identity guard also protects against a provider that ignores cancellation.
    func resolveNow() async {
        guard step == .resolving, let barcode, activeLookupID == nil,
              !Task.isCancelled else { return }
        let requestID = UUID()
        activeLookupID = requestID
        defer {
            if activeLookupID == requestID {
                activeLookupID = nil
            }
        }
        let resolved = await lookup.resolve(barcode: barcode.payload)
        guard step == .resolving, activeLookupID == requestID,
              self.barcode == barcode, !Task.isCancelled else { return }
        switch resolved {
        case .found(let result):
            product = result
            enterDateScan()
        case .notFound:
            product = nil
            step = .unknownBarcode
        case .providerUnavailable(let message):
            providerFailureMessage = message
            step = .providerFailure
        }
    }

    /// Provider errors still offer the same explicit classification form as
    /// an unknown barcode; nothing is silently classified or saved.
    func classifyManually() {
        guard step == .providerFailure else { return }
        providerFailureMessage = nil
        step = .unknownBarcode
    }

    /// PRD-BAR-003: an unknown barcode continues into generic classification.
    func classifyUnknown(genericName: String, categoryID: String, brand: String?) {
        guard step == .unknownBarcode, !genericName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        product = ProductLookupResult(
            genericName: genericName,
            normalizedCategoryID: categoryID,
            brand: brand,
            packageAmountText: nil,
            thumbnailURLString: nil,
            source: .user
        )
        enterDateScan()
    }

    // MARK: Date scanning

    private func enterDateScan() {
        dateScanID = UUID()
        dateCandidates = []
        dateCameraFailed = false
        step = .dateScan
    }

    /// Recognized OCR texts and bounding regions become ranked suggestions.
    func handleRecognizedTexts(_ texts: [String], sessionID: UUID) {
        guard step == .dateScan, sessionID == dateScanID else { return }
        dateCandidates = parser.parseAll(texts, now: clock.now())
    }

    /// Preserve the resolved product, but discard unconfirmed suggestions
    /// and retire this camera session. Manual date and skip remain available.
    func dateCameraUnavailable(sessionID: UUID) {
        guard step == .dateScan, sessionID == dateScanID else { return }
        dateScanID = UUID()
        dateCandidates = []
        dateCameraFailed = true
        step = .dateCameraUnavailable
    }

    func selectCandidate(_ candidate: ParsedDateCandidate) {
        guard step == .dateScan, dateCandidates.contains(candidate) else { return }
        step = .confirmDate(candidate)
    }

    func openManualDate() {
        guard step == .dateScan || step == .dateCameraUnavailable else { return }
        step = .confirmDate(nil)
    }

    /// Returns from a date confirmation to the OCR step to scan again.
    func backToDateScan() {
        guard case .confirmDate = step else { return }
        if dateCameraFailed {
            step = .dateCameraUnavailable
        } else {
            enterDateScan()
        }
    }

    /// PRD-DAT-004: the user can always skip scanning and enter a date
    /// manually; the confirmation screen below is the manual fallback.
    func confirmDate(_ date: Date, kind: PrintedDateKind, yearWasInferred: Bool, sourceText: String?) {
        guard case .confirmDate = step else { return }
        dateConfirmation = ScannedDateConfirmation(
            date: date,
            kind: kind,
            yearWasInferred: yearWasInferred,
            sourceText: sourceText
        )
        finish()
    }

    func skipDate() {
        guard step == .dateScan || step == .dateCameraUnavailable else { return }
        dateConfirmation = nil
        finish()
    }

    // MARK: Completion

    private func finish() {
        guard let barcode, let resolvedProduct = product, step != .done else { return }
        outcome = ScanOutcome(
            barcode: barcode.payload,
            genericName: resolvedProduct.genericName,
            normalizedCategoryID: resolvedProduct.normalizedCategoryID,
            brand: resolvedProduct.brand,
            packageAmountText: resolvedProduct.packageAmountText,
            dateChoice: dateConfirmation.map {
                ItemDateChoice.manual(date: $0.date, kind: $0.kind)
            },
            source: resolvedProduct.source
        )
        step = .done
    }

    /// Exits without producing an outcome (Cancel).
    func cancel() {
        guard step != .done else { return }
        activeLookupID = nil
        outcome = nil
        step = .done
    }
}
