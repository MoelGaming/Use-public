import Foundation
import SwiftUI

/// Separate explicit save operation; other item edits never participate in a
/// second transaction or silently clear this optional value.
struct RemainingAmountEditorView: View {
    let item: FoodItemRecord
    @Environment(\.dismiss) private var dismiss
    @Environment(\.appEnvironment) private var environment
    @State private var known: Bool
    @State private var percent: String
    @State private var errorMessage: String?

    init(item: FoodItemRecord) {
        self.item = item
        _known = State(initialValue: item.remainingFraction != nil)
        _percent = State(initialValue: item.remainingFraction.map {
            RemainingAmountInput.percentText(for: $0, decimalSeparator: Locale.current.decimalSeparator ?? ".")
        } ?? "")
    }

    private var fraction: Decimal? {
        RemainingAmountInput.fraction(from: percent, decimalSeparator: Locale.current.decimalSeparator ?? ".")
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle("Remaining amount known", isOn: $known)
                        .accessibilityIdentifier("remaining-known-toggle")
                    if known {
                        TextField("Percentage remaining (0–100)", text: $percent)
                            .keyboardType(.decimalPad)
                            .accessibilityIdentifier("remaining-percent-field")
                        if !percent.isEmpty && fraction == nil {
                            Text("Enter a percentage from 0 to 100.")
                                .foregroundStyle(UseColor.pastRecommendation)
                        }
                    }
                } footer: {
                    Text("This is an estimate of how much is left. Unknown is not zero; setting zero does not remove the food item.")
                }
            }
            .navigationTitle("Remaining amount")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") { save() }
                        .disabled(known && fraction == nil)
                        .accessibilityIdentifier("remaining-save-button")
                }
            }
            .alert("Could not save remaining amount", isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) { errorMessage = nil }
            } message: {
                Text(errorMessage ?? "")
            }
        }
    }

    private func save() {
        guard !known || fraction != nil else { return }
        guard let environment else {
            errorMessage = "Storage is not available."
            return
        }
        do {
            try environment.foodRepository.setRemainingFraction(item, fraction: known ? fraction : nil)
            dismiss()
        } catch {
            errorMessage = (error as? UseError)?.errorDescription ?? error.localizedDescription
        }
    }
}
