//
//  ScanFlowView.swift
//  Use
//
//  Created by Use project contributors on 06/08/2026.
//

import SwiftUI

/// Multi-step scanning flow: barcode → product resolution (with unknown-barcode
/// classification) → printed-date OCR or manual date → explicit confirmation.
/// Every camera and parsing result is a suggestion; nothing is persisted here.
struct ScanFlowView: View {
    @Environment(\.openURL) private var openURL
    @Environment(\.appEnvironment) private var environment

    @State private var model: ScanFlowModel?

    let onComplete: (ScanOutcome) -> Void
    let onManualEntry: () -> Void
    let onCancel: () -> Void

    var body: some View {
        NavigationStack {
            Group {
                if let model {
                    content(for: model)
                } else {
                    ProgressView()
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel", action: cancelFlow)
                        .accessibilityIdentifier("scan-cancel-button")
                }
            }
        }
        .task { await start() }
        .task(id: model?.step) {
            guard let model, model.step == .resolving else { return }
            await model.resolveNow()
        }
        .onChange(of: model?.outcome) { _, outcome in
            guard let outcome else { return }
            onComplete(outcome)
        }
        .onDisappear {
            model?.cancel()
        }
    }

    private func cancelFlow() {
        model?.cancel()
        onCancel()
    }

    private func manualEntry() {
        model?.cancel()
        onManualEntry()
    }

    @MainActor
    private func start() async {
        guard model == nil, !Task.isCancelled, let environment else { return }
        model = ScanFlowModel(
            scanner: environment.barcodeScanner,
            lookup: environment.productLookup,
            parser: environment.dateTextParser,
            clock: environment.clock
        )
        await model?.begin()
    }

    private var title: String {
        switch model?.step {
        case .scanning: "Scan barcode"
        case .dateScan, .dateCameraUnavailable, .confirmDate: "Scan date"
        case .unknownBarcode: "Name it"
        default: "Scan"
        }
    }

    @ViewBuilder
    private func content(for model: ScanFlowModel) -> some View {
        switch model.step {
        case .ready, .requestingPermission:
            ProgressView()
        case .scanning:
            BarcodeScanStepView(
                mode: UseLaunchSettings.scanMode,
                onScan: { model.handleScannedBarcode($0) },
                onUnavailable: { model.barcodeCameraUnavailable() }
            )
        case .resolving:
            ProgressView("Looking up product…")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .unknownBarcode:
            ProductResolveView(
                onConfirm: { name, category, brand in
                    model.classifyUnknown(genericName: name, categoryID: category, brand: brand)
                },
                onCancel: cancelFlow
            )
        case .dateScan:
            dateStep(model)
        case .dateCameraUnavailable:
            ScanFallbackView(
                title: "Date camera unavailable",
                detail: "Your product details are kept. Enter the printed date manually or choose no date label.",
                systemImage: "camera",
                primaryTitle: "Enter date manually",
                primaryAction: { model.openManualDate() },
                secondaryTitle: "No date label",
                secondaryAction: { model.skipDate() }
            )
        case .confirmDate(let candidate):
            DateConfirmView(
                candidate: candidate,
                onConfirm: { date, kind, inferred, source in
                    model.confirmDate(date, kind: kind, yearWasInferred: inferred, sourceText: source)
                },
                onBack: { model.backToDateScan() }
            )
        case .permissionDenied:
            ScanFallbackView(
                title: "Camera access is off",
                detail: "Scanning uses the camera for barcodes and printed dates. You can still add everything manually.",
                systemImage: "camera.fill",
                primaryTitle: "Enter item manually",
                primaryAction: manualEntry,
                secondaryTitle: "Open Settings",
                secondaryAction: {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        openURL(url)
                    }
                }
            )
        case .cameraUnavailable:
            ScanFallbackView(
                title: "Camera unavailable",
                detail: "The scanner needs a camera, which is not available right now. Add the item manually instead.",
                systemImage: "camera",
                primaryTitle: "Enter item manually",
                primaryAction: manualEntry,
                secondaryTitle: nil,
                secondaryAction: nil
            )
        case .providerFailure:
            ScanFallbackView(
                title: "Product lookup unavailable",
                detail: model.providerFailureMessage ?? "The product service could not be reached.",
                systemImage: "wifi.exclamationmark",
                primaryTitle: "Try again",
                primaryAction: { model.retryProvider() },
                secondaryTitle: "Add it manually",
                secondaryAction: { model.classifyManually() }
            )
        case .done:
            Color.clear
        }
    }

    @ViewBuilder
    private func dateStep(_ model: ScanFlowModel) -> some View {
        let sessionID = model.dateScanID
        VStack(spacing: 0) {
            DateScanStepView(
                mode: UseLaunchSettings.scanMode,
                onTexts: { model.handleRecognizedTexts($0, sessionID: sessionID) },
                onUnavailable: { model.dateCameraUnavailable(sessionID: sessionID) }
            )
            .id(sessionID)
            .frame(height: 280)
            .clipShape(
                UnevenRoundedRectangle(topLeadingRadius: UseMetrics.cardRadius, topTrailingRadius: UseMetrics.cardRadius)
            )
            .overlay(alignment: .top) {
                Label("Point the camera at the printed date", systemImage: "text.viewfinder")
                    .font(UseTypography.supporting)
                    .padding(UseSpacing.base)
                    .background(.thinMaterial, in: Capsule())
                    .padding(UseSpacing.gutter)
            }

            List {
                if model.dateCandidates.isEmpty {
                    Label(
                        "No date recognized yet. Try again, enter it manually, or choose no date.",
                        systemImage: "doc.questionmark"
                    )
                    .font(UseTypography.body)
                    .foregroundStyle(UseColor.textSecondary)
                } else {
                    ForEach(model.dateCandidates, id: \.self) { candidate in
                        Button {
                            model.selectCandidate(candidate)
                        } label: {
                            DateCandidateRow(candidate: candidate)
                        }
                        .frame(minHeight: UseMetrics.minimumTarget)
                        .accessibilityIdentifier("date-candidate")
                    }
                }

                Section {
                    Button("Enter date manually") {
                        model.openManualDate()
                    }
                    .frame(minHeight: UseMetrics.minimumTarget)
                    .accessibilityIdentifier("enter-date-manually")

                    Button("No date label") {
                        model.skipDate()
                    }
                    .frame(minHeight: UseMetrics.minimumTarget)
                    .accessibilityIdentifier("no-date-button")
                }
            }
        }
    }
}

/// A ranked OCR candidate as a tappable suggestion. OCR is never confirmed
/// until the user acts on it (PRD-DAT-002).
struct DateCandidateRow: View {
    let candidate: ParsedDateCandidate

    var body: some View {
        HStack(spacing: UseSpacing.gutter) {
            Image(systemName: "calendar.badge.clock")
                .font(.system(size: 22))
                .foregroundStyle(confidenceColor)

            VStack(alignment: .leading, spacing: 2) {
                Text(candidate.date, format: .dateTime.day().month(.wide).year())
                    .font(UseTypography.bodyBold)
                    .foregroundStyle(UseColor.textPrimary)
                Label {
                    Text(kindTitle)
                } icon: {
                    Image(systemName: kindSymbol)
                }
                .font(UseTypography.supporting)
                .foregroundStyle(UseColor.textSecondary)
            }

            Spacer()

            Text(confidenceTitle)
                .font(UseTypography.supporting)
                .padding(.horizontal, UseSpacing.base)
                .padding(.vertical, 4)
                .background(confidenceTint, in: Capsule())
        }
    }

    private var kindTitle: String {
        switch candidate.kind {
        case .useBy: "Use by"
        case .bestBefore: "Best before"
        case .unknown: "Date kind unknown"
        }
    }

    private var kindSymbol: String {
        switch candidate.kind {
        case .useBy: "exclamationmark.triangle"
        case .bestBefore: "checkmark.gauge"
        case .unknown: "questionmark"
        }
    }

    private var confidenceTitle: String {
        switch candidate.confidence {
        case .high: "High confidence"
        case .medium: "Check it"
        case .low: "Low confidence"
        }
    }

    private var confidenceColor: Color {
        switch candidate.confidence {
        case .high: UseColor.fresh
        case .medium: UseColor.useSoon
        case .low: UseColor.textSecondary
        }
    }

    private var confidenceTint: Color {
        switch candidate.confidence {
        case .high: UseColor.freshTint
        case .medium: UseColor.useSoonTint
        case .low: UseColor.surface
        }
    }
}

/// Shared permission/availability fallback with manual entry always available.
struct ScanFallbackView: View {
    let title: String
    let detail: String
    let systemImage: String
    let primaryTitle: String
    let primaryAction: () -> Void
    let secondaryTitle: String?
    let secondaryAction: (() -> Void)?

    var body: some View {
        ContentUnavailableView {
            Label(title, systemImage: systemImage)
        } description: {
            Text(detail)
        } actions: {
            Button {
                primaryAction()
            } label: {
                Text(primaryTitle)
                    .font(UseTypography.button)
                    .frame(minHeight: UseMetrics.minimumTarget)
            }
            .buttonStyle(.borderedProminent)
            .accessibilityIdentifier("scan-fallback-primary")

            if let secondaryTitle, let secondaryAction {
                Button(secondaryTitle, action: secondaryAction)
                    .frame(minHeight: 44)
                    .accessibilityIdentifier("scan-fallback-secondary")
            }
        }
    }
}

#Preview {
    ScanFlowView(onComplete: { _ in }, onManualEntry: {}, onCancel: {})
        .environment(\.appEnvironment, AppEnvironment.preview())
}