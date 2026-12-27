//
//  RecipeDetailSheet.swift
//  Use
//
//  Created by Use project contributors on 08/08/2026.
//

import SwiftUI

/// Ingredient-by-ingredient availability for one recipe, plus preparation
/// steps. Wording stays cautious: unknown quantities are never presented as
/// confirmed, and nothing here implies food safety (PRD-REC-003, PRD-GOB-004).
struct RecipeDetailSheet: View {
    let analysis: RecipeAnalysis
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(analysis.recipe.title)
                            .font(UseTypography.sectionTitle)
                            .foregroundStyle(UseColor.textPrimary)
                        if let summary = analysis.recipe.summary {
                            Text(summary)
                                .font(UseTypography.body)
                                .foregroundStyle(UseColor.textSecondary)
                        }
                    }
                    .padding(.vertical, 4)
                } footer: {
                    Text(
                        "Matching runs on your device using your current inventory. Unknown quantities are marked \"unsure\" — check what you actually have before cooking."
                    )
                }

                if !analysis.recipe.steps.isEmpty {
                    Section("How to make it") {
                        ForEach(Array(analysis.recipe.steps.enumerated()), id: \.offset) { index, step in
                            HStack(alignment: .top, spacing: UseSpacing.base) {
                                Text("\(index + 1)")
                                    .font(UseTypography.countdown)
                                    .foregroundStyle(UseColor.textSecondary)
                                Text(step)
                                    .font(UseTypography.body)
                                    .foregroundStyle(UseColor.textPrimary)
                            }
                        }
                    }
                }

                Section("Ingredients") {
                    ForEach(analysis.ingredientMatches) { match in
                        ingredientRow(match)
                    }
                }
            }
            .navigationTitle("Recipe")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .accessibilityIdentifier("recipe-detail-done-button")
                }
            }
        }
        .presentationDragIndicator(.visible)
    }

    @ViewBuilder
    private func ingredientRow(_ match: MatchedIngredient) -> some View {
        HStack(spacing: UseSpacing.base) {
            Image(systemName: statusIcon(match.availability))
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(statusColor(match.availability))
                .frame(width: 28)

            VStack(alignment: .leading, spacing: 2) {
                Text(match.ingredient.name)
                    .font(UseTypography.bodyBold)
                    .foregroundStyle(UseColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                if let amount = match.ingredient.amount?.displayText {
                    Text(amount)
                        .font(UseTypography.supporting)
                        .foregroundStyle(UseColor.textSecondary)
                }
                Text(statusLine(match))
                    .font(UseTypography.supporting)
                    .foregroundStyle(UseColor.textSecondary)
            }

            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(
            [match.ingredient.name, match.ingredient.amount?.displayText, statusLine(match)]
                .compactMap { $0 }.joined(separator: ", ")
        )
    }

    private func statusIcon(_ status: IngredientAvailability) -> String {
        switch status {
        case .satisfied: "checkmark.circle.fill"
        case .uncertainQuantity: "questionmark.circle"
        case .insufficient: "minus.circle"
        case .missing: "xmark.circle"
        }
    }

    private func statusColor(_ status: IngredientAvailability) -> Color {
        switch status {
        case .satisfied: UseColor.fresh
        case .uncertainQuantity: UseColor.useSoon
        case .insufficient: UseColor.pastRecommendation
        case .missing: UseColor.textSecondary
        }
    }

    private func statusLine(_ match: MatchedIngredient) -> String {
        switch match.availability {
        case .satisfied:
            let names = match.matchedItemNames.joined(separator: ", ")
            return names.isEmpty ? "Enough is on hand." : "Using: \(names)."
        case .uncertainQuantity:
            return "Present, but the amount is unsure — check first."
        case .insufficient:
            return "Present, but not enough for this recipe."
        case .missing:
            return "Not in your inventory."
        }
    }
}

#Preview {
    RecipeDetailSheet(
        analysis: RecipeMatcher.analysis(
            recipe: MockRecipeCatalog.recipes[1],
            items: [],
            now: Date(),
            calendar: .current
        )
    )
}