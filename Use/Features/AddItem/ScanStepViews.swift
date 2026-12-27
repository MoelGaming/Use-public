//
//  ScanStepViews.swift
//  Use
//
//  Created by Use project contributors on 06/08/2026.
//

import SwiftUI

/// Switches between the live camera and the launch-argument mock scanner for
/// the barcode step. Live camera work stops on disappear.
struct BarcodeScanStepView: View {
    let mode: ScanMode
    let onScan: (ScannedBarcode) -> Void
    let onUnavailable: () -> Void

    var body: some View {
        switch mode {
        case .live:
            CameraScannerView(mode: .barcode, onBarcode: onScan, onTexts: { _ in }, onUnavailable: onUnavailable)
                .ignoresSafeArea()
        case .mock:
            MockBarcodeScanView(onScan: onScan)
        }
    }
}

/// Switches between the live camera and the launch-arg mock scanner for the
/// date OCR step.
struct DateScanStepView: View {
    let mode: ScanMode
    let onTexts: ([String]) -> Void
    let onUnavailable: () -> Void

    var body: some View {
        switch mode {
        case .live:
            CameraScannerView(mode: .text, onBarcode: { _ in }, onTexts: onTexts, onUnavailable: onUnavailable)
        case .mock:
            MockDateScanView(onTexts: onTexts)
        }
    }
}