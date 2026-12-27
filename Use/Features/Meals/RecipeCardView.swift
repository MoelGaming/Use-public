//
//  RecipeCardView.swift
//  Use
//
//  Created by Use project contributors on 08/08/2026.
//

import SwiftUI

/// Wide recipe card, approximately 16:10 per `docs/DESIGN_SYSTEM.md` section
/// 11. Image top, white label strip with the recipe title, a match pill such
/// as "5/6", and explicit missing/uncertain/urgent lines. Missing images
/// always fall back to bundled artwork so the card stays usable.
struct RecipeCardView: View {
    /// Recipe + analysis that powers the pill and lines.
    let analysis: RecipeAnalysis
    /// Called when the user opens this recipe.
    var onSelect: (() -> Void)?

    var body: some View {
        Button {
            onSelect?()
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                artwork
                labelStrip
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(UseColor.surface, in: RoundedRectangle(cornerRadius: UseMetrics.largeCardRadius))
            .overlay(
                RoundedRectangle(cornerRadius: UseMetrics.largeCardRadius)
                    .stroke(UseColor.textPrimary.opacity(0.08), lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.06), radius: 12, y: 4)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityHint("Opens the recipe with ingredient details.")
        .accessibilityIdentifier("recipe-card-\(analysis.recipe.id)")
    }

    /// Authored local vector artwork; no network or optional image dependency.
    private var artwork: some View {
        RecipeIllustration(recipeID: analysis.recipe.id)
            .aspectRatio(16 / 9, contentMode: .fit)
            .frame(maxWidth: .infinity)
            .clipped()
            .accessibilityHidden(true)
    }

    private var labelStrip: some View {
        VStack(alignment: .leading, spacing: 6) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    title
                        .fixedSize(horizontal: true, vertical: false)
                    Spacer(minLength: 0)
                    matchPill
                }
                VStack(alignment: .leading, spacing: 6) {
                    title
                    matchPill
                }
            }

            if analysis.urgentIngredientCount > 0, let urgentLine {
                Label(urgentLine, systemImage: "clock.fill")
                    .font(UseTypography.supporting)
                    .foregroundStyle(UseColor.useSoon)
            }
            if analysis.uncertainCount > 0, let uncertainLine {
                Label(uncertainLine, systemImage: "questionmark.circle")
                    .font(UseTypography.supporting)
                    .foregroundStyle(UseColor.textSecondary)
            }
            if let missingLine {
                Label(missingLine, systemImage: "cart.badge.plus")
                    .font(UseTypography.supporting)
                    .foregroundStyle(UseColor.textSecondary)
            }
        }
        .padding(UseSpacing.gutter)
    }

    private var title: some View {
        Text(analysis.recipe.title)
            .font(UseTypography.bodyBold)
            .foregroundStyle(UseColor.textPrimary)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// Green match pill like "5/6" from `DESIGN_SYSTEM.md` section 11.
    private var matchPill: some View {
        Text("\(analysis.presentCount)/\(analysis.totalIngredientCount)")
            .font(UseTypography.countdown)
            .foregroundStyle(UseColor.fresh)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(UseColor.freshTint, in: Capsule())
            .fixedSize(horizontal: true, vertical: false)
            .accessibilityLabel("\(analysis.presentCount) of \(analysis.totalIngredientCount) ingredients available")
    }

    private var urgentLine: String? {
        guard analysis.urgentIngredientCount > 0 else { return nil }
        let count = analysis.urgentIngredientCount
        return "\(count) ingredient\(count == 1 ? " uses" : "s use") items due soon"
    }

    private var uncertainLine: String? {
        guard analysis.uncertainCount > 0 else { return nil }
        let count = analysis.uncertainCount
        return "\(count) amount\(count == 1 ? "" : "s") unsure"
    }

    /// Confirmed-missing and short-on-quantity names, first few only.
    private var missingLine: String? {
        let names = analysis.ingredientMatches
            .filter { $0.availability == .missing || $0.availability == .insufficient }
            .map(\.ingredient.name)
        guard !names.isEmpty else { return nil }
        let shown = names.prefix(3).joined(separator: ", ")
        let suffix = names.count > 3 ? " +\(names.count - 3)" : ""
        return "Missing: \(shown)\(suffix)"
    }

    private var accessibilityLabel: String {
        var parts = ["\(analysis.recipe.title)"]
        parts.append("\(analysis.presentCount) of \(analysis.totalIngredientCount) ingredients available")
        if analysis.urgentIngredientCount > 0 {
            parts.append(urgentLine ?? "")
        }
        if analysis.uncertainCount > 0, let uncertainLine {
            parts.append(uncertainLine)
        }
        if let missingLine {
            parts.append(missingLine)
        }
        return parts.filter { !$0.isEmpty }.joined(separator: ". ")
    }
}

#Preview {
    RecipeCardView(
        analysis: RecipeMatcher.analysis(
            recipe: MockRecipeCatalog.recipes[1],
            items: [],
            now: Date(),
            calendar: .current
        )
    )
    .frame(width: 320)
    .padding()
}