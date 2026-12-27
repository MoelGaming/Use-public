//
//  OpenedDateSheet.swift
//  Use
//
//  Created by Use project contributors on 05/08/2026.
//

import SwiftUI

/// Mark as Opened with an editable opening date, plus undo (remove opening).
/// PRD-OPE-001..004. Defaults to the current local calendar date.
struct OpenedDateSheet: View {
    let item: FoodItemRecord

    @Environment(\.dismiss) private var dismiss
    @Environment(\.appEnvironment) private var environment

    @State private var openedDate: Date
    @State private var errorMessage: String?

    init(item: FoodItemRecord) {
        self.item = item
        _openedDate = State(initialValue: item.openedAt ?? Calendar.current.startOfDay(for: Date()))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    DatePicker("Opened on", selection: $openedDate, displayedComponents: .date)
                } footer: {
                    Text("Opening preserves the original printed date and immediately recalculates the visible recommendation.")
                }

                if item.openedAt != nil {
                    Section {
                        Button("Remove opening", role: .destructive) {
                            removeOpening()
                        }
                    }
                }

                Section {
                    Text(explanationBody)
                        .font(UseTypography.supporting)
                        .foregroundStyle(UseColor.textSecondary)
                }
            }
            .navigationTitle(item.openedAt == nil ? "Mark as opened" : "Opening date")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") { save() }
                        .font(UseTypography.button)
                        .accessibilityIdentifier("save-opened-date-button")
                }
            }
            .alert("Could not save", isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) { errorMessage = nil }
            } message: {
                Text(errorMessage ?? "")
            }
        }
    }

    private var explanationBody: String {
        ExplanationKey.for(basis: item.recommendationBasis).body
    }

    private func save() {
        guard let environment else { return }
        do {
            if item.openedAt == nil {
                try environment.foodRepository.markOpened(item, openedAt: openedDate)
            } else {
                try environment.foodRepository.updateOpenedDate(item, openedAt: openedDate)
            }
            dismiss()
        } catch {
            errorMessage = (error as? UseError)?.errorDescription ?? error.localizedDescription
        }
    }

    private func removeOpening() {
        guard let environment else { return }
        do {
            try environment.foodRepository.clearOpened(item)
            dismiss()
        } catch {
            errorMessage = (error as? UseError)?.errorDescription ?? error.localizedDescription
        }
    }
}