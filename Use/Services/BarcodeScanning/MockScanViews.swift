//
//  MockScanViews.swift
//  Use
//
//  Created by Use project contributors on 06/08/2026.
//

import SwiftUI

/// Simulated barcode scan driven by launch arguments, used by UI tests and
/// previews. Never touches the camera; see `UseLaunchSettings`.
struct MockBarcodeScanView: View {
    let onScan: (ScannedBarcode) -> Void

    var body: some View {
        VStack(spacing: UseSpacing.base) {
            ProgressView()
                .controlSize(.large)
            Text("Simulated barcode scan…")
                .font(UseTypography.body)
                .foregroundStyle(UseColor.textSecondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityIdentifier("mock-barcode-scan")
        .task {
            do { try await Task.sleep(for: .milliseconds(600)) } catch { return }
            guard !Task.isCancelled, let payload = UseLaunchSettings.mockBarcode else { return }
            onScan(ScannedBarcode(payload: payload, symbology: "ean13", timestamp: Date()))
        }
    }
}

/// Simulated date OCR driven by launch arguments. Recognized text is handed to
/// the parser exactly like the live camera would.
struct MockDateScanView: View {
    let onTexts: ([String]) -> Void

    var body: some View {
        VStack(spacing: UseSpacing.base) {
            ProgressView()
                .controlSize(.large)
            Text("Simulated date scan…")
                .font(UseTypography.body)
                .foregroundStyle(UseColor.textSecondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityIdentifier("mock-date-scan")
        .task {
            do { try await Task.sleep(for: .milliseconds(400)) } catch { return }
            guard !Task.isCancelled else { return }
            let texts = UseLaunchSettings.mockDateTexts
            guard !texts.isEmpty else { return }
            onTexts(texts)
        }
    }
}
