//
//  DateConfirmView.swift
//  Use
//
//  Created by Use project contributors on 06/08/2026.
//

import SwiftUI

/// Explicit date confirmation and correction (PRD-DAT-001..005). Every
/// recognized date must be confirmed or corrected here; an inferred year is
/// called out non-colorfully; the date kind stays a first-class choice.
struct DateConfirmView: View {
    let candidate: ParsedDateCandidate?
    let onConfirm: (Date, PrintedDateKind, Bool, String?) -> Void
    let onBack: () -> Void

    @State private var date: Date
    @State private var kind: PrintedDateKind
    @State private var yearWasInferred: Bool
    @State private var sourceText: String?

    init(
        candidate: ParsedDateCandidate?,
        onConfirm: @escaping (Date, PrintedDateKind, Bool, String?) -> Void,
        onBack: @escaping () -> Void
    ) {
        self.candidate = candidate
        self.onConfirm = onConfirm
        self.onBack = onBack
        _date = State(initialValue: candidate?.date ?? Date())
        _kind = State(initialValue: candidate?.kind ?? .useBy)
        _yearWasInferred = State(initialValue: candidate?.yearWasInferred ?? false)
        _sourceText = State(initialValue: candidate?.sourceText)
    }

    var body: some View {
        Form {
            if let candidate {
                Section {
                    Text(candidate.sourceText)
                        .font(UseTypography.body)
                        .accessibilityLabel("Recognized text: \(candidate.sourceText)")
                } header: {
                    Text("Recognized on the package")
                }
            }

            Section {
                DatePicker(
                    "Date",
                    selection: $date,
                    displayedComponents: .date
                )
                .accessibilityIdentifier("confirm-date-picker")

                Picker("Kind", selection: $kind) {
                    Text("Use by").tag(PrintedDateKind.useBy)
                    Text("Best before").tag(PrintedDateKind.bestBefore)
                    Text("Unknown printed date").tag(PrintedDateKind.unknown)
                }
                .accessibilityIdentifier("confirm-date-kind")
            } header: {
                Text("Printed date")
            }

            if yearWasInferred {
                Section {
                    Label(
                        "The year was inferred. Check it above before confirming.",
                        systemImage: "questionmark.circle"
                    )
                    .font(UseTypography.supporting)
                    .accessibilityIdentifier("inferred-year-warning")
                }
            }

            Section {
                Button("Confirm date") {
                    onConfirm(date, kind, yearWasInferred, sourceText)
                }
                .font(UseTypography.button)
                .frame(maxWidth: .infinity, minHeight: UseMetrics.minimumTarget)
                .accessibilityIdentifier("confirm-scanned-date-button")

                Button("Choose a different date") {
                    onBack()
                }
                .font(UseTypography.body)
                .frame(minHeight: UseMetrics.minimumTarget)
                .accessibilityIdentifier("back-to-date-scan")
            }
        }
        .navigationTitle(candidate == nil ? "Enter date" : "Confirm date")
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview {
    NavigationStack {
        DateConfirmView(candidate: nil, onConfirm: { _, _, _, _ in }, onBack: {})
    }
}