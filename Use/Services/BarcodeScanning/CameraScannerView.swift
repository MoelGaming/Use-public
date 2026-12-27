//
//  CameraScannerView.swift
//  Use
//
//  Created by Use project contributors on 06/08/2026.
//

import SwiftUI
import UIKit
import Vision
import VisionKit

/// Native camera preview via VisionKit's `DataScannerViewController`.
///
/// Barcode mode recognizes retail symbologies and emits one confirmed scan
/// (the flow stops after it). Text mode emits recognized transcripts for date
/// OCR; OCR output is only ever a suggestion.
///
/// Camera work starts on appear and STOPS on disappear so no capture happens
/// while the scanner is inactive (PRD performance requirement).
struct CameraScannerView: UIViewControllerRepresentable {
    enum Mode {
        case barcode
        case text
    }

    let mode: Mode
    let onBarcode: (ScannedBarcode) -> Void
    let onTexts: ([String]) -> Void
    let onUnavailable: () -> Void

    func makeUIViewController(context: Context) -> ScannerHostViewController {
        ScannerHostViewController(mode: mode, onBarcode: onBarcode, onTexts: onTexts, onUnavailable: onUnavailable)
    }

    func updateUIViewController(_ uiViewController: ScannerHostViewController, context: Context) {}

    static func dismantleUIViewController(_ uiViewController: ScannerHostViewController, coordinator: Void) {
        uiViewController.tearDown()
    }
}

/// Hosts a `DataScannerViewController` and forwards typed observations.
final class ScannerHostViewController: UIViewController, DataScannerViewControllerDelegate {
    private let mode: CameraScannerView.Mode
    private let onBarcode: (ScannedBarcode) -> Void
    private let onTexts: ([String]) -> Void
    private let onUnavailable: () -> Void
    private var scanner: DataScannerViewController?
    private var knownTexts: [String] = []
    private var isActive = false
    private var isFinished = false

    init(mode: CameraScannerView.Mode, onBarcode: @escaping (ScannedBarcode) -> Void, onTexts: @escaping ([String]) -> Void, onUnavailable: @escaping () -> Void) {
        self.mode = mode
        self.onBarcode = onBarcode
        self.onTexts = onTexts
        self.onUnavailable = onUnavailable
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        guard DataScannerViewController.isSupported, DataScannerViewController.isAvailable else { return }
        let scanner = makeScanner()
        self.scanner = scanner
        addChild(scanner)
        scanner.view.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scanner.view)
        NSLayoutConstraint.activate([
            scanner.view.topAnchor.constraint(equalTo: view.topAnchor),
            scanner.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            scanner.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scanner.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
        ])
        scanner.didMove(toParent: self)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard !isFinished else { return }
        isActive = true
        guard let scanner, DataScannerViewController.isSupported,
              DataScannerViewController.isAvailable else {
            reportUnavailable()
            return
        }
        guard !scanner.isScanning else { return }
        knownTexts = []
        do {
            try scanner.startScanning()
        } catch {
            reportUnavailable()
        }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        stopIfScanning()
    }

    private func stopIfScanning() {
        // Reject queued delegate events before stopping the native camera.
        isActive = false
        guard let scanner, scanner.isScanning else { return }
        scanner.stopScanning()
    }

    func tearDown() {
        isFinished = true
        stopIfScanning()
        scanner?.delegate = nil
    }

    private func reportUnavailable() {
        guard isActive, !isFinished else { return }
        isFinished = true
        stopIfScanning()
        onUnavailable()
    }

    // MARK: DataScannerViewControllerDelegate

    func dataScanner(
        _ dataScanner: DataScannerViewController,
        becameUnavailableWithError error: DataScannerViewController.ScanningUnavailable
    ) {
        guard dataScanner === scanner else { return }
        reportUnavailable()
    }

    func dataScanner(
        _ dataScanner: DataScannerViewController,
        didAdd addedItems: [RecognizedItem],
        allItems: [RecognizedItem]
    ) {
        guard isActive, !isFinished, dataScanner === scanner else { return }
        switch mode {
        case .barcode:
            for item in addedItems {
                guard case .barcode(let barcode) = item,
                      let payload = barcode.payloadStringValue, !payload.isEmpty else {
                    continue
                }
                isFinished = true
                stopIfScanning()
                onBarcode(ScannedBarcode(
                    payload: payload,
                    symbology: String(describing: barcode.observation.symbology),
                    timestamp: Date()
                ))
                return
            }
        case .text:
            var texts: [String] = []
            for item in allItems {
                guard case .text(let text) = item else { continue }
                let transcript = text.transcript.trimmingCharacters(in: .whitespacesAndNewlines)
                if !transcript.isEmpty && !texts.contains(transcript) {
                    texts.append(transcript)
                }
            }
            guard texts != knownTexts else { return }
            knownTexts = texts
            onTexts(texts)
        }
    }

    // MARK: Scanner

    private func makeScanner() -> DataScannerViewController {
        let dataTypes: Set<DataScannerViewController.RecognizedDataType>
        switch mode {
        case .barcode:
            dataTypes = [.barcode(symbologies: [.ean13, .ean8, .upce, .code128])]
        case .text:
            dataTypes = [.text(languages: ["en", "da", "de", "sv"])]
        }
        let scanner = DataScannerViewController(
            recognizedDataTypes: dataTypes,
            qualityLevel: .balanced,
            recognizesMultipleItems: false,
            isHighFrameRateTrackingEnabled: true,
            isPinchToZoomEnabled: true,
            isGuidanceEnabled: true,
            isHighlightingEnabled: true
        )
        scanner.delegate = self
        return scanner
    }
}
