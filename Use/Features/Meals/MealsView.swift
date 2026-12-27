//
//  MealsView.swift
//  Use
//
//  Created by Use project contributors on 04/08/2026.
//

import SwiftData
import SwiftUI

/// Meals tab: Make Now and Almost Possible recipe sections matched against the
/// current inventory on-device. Provider failures and missing images degrade
/// gracefully; nothing is ever fetched from the network in the beta
/// (PRD-REC-001..006).
struct MealsView: View {
    @Environment(\.appEnvironment) private var environment
    @Query private var items: [FoodItemRecord]
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    @State private var viewModel = MealsViewModel(service: nil)

    /// Triggers re-analysis when inventory or fresh content changes.
    private var inputSignature: String {
        items
            .map { "\($0.id.uuidString):\($0.modifiedAt.timeIntervalSince1970):\($0.quantityValue ?? 0)" }
            .joined(separator: "|")
    }

    var body: some View {
        NavigationStack {
            content
                .navigationTitle("Meals")
                .navigationBarTitleDisplayMode(.inline)
                .task(id: inputSignature) {
                    viewModel.setService(environment?.recipeService)
                    viewModel.setRecencyDefaults(environment?.defaults)
                    await viewModel.update(
                        items: items.map(\.recipeInput),
                        now: environment?.clock.now() ?? Date(),
                        calendar: .current
                    )
                }
                .blocksQuickRoutes(_detail != nil)
                .sheet(item: detail) { detail in
                    RecipeDetailSheet(analysis: detail.analysis)
                }
        }
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.loadState {
        case .idle, .loading:
            ProgressView("Loading recipe ideas…")
                .accessibilityIdentifier("meals-loading")
        case .unavailable(let message):
            unavailable(message)
        case .loaded:
            if items.isEmpty {
                emptyInventory
            } else if viewModel.makeNow.isEmpty && viewModel.almostPossible.isEmpty {
                noConnections
            } else {
                sections
            }
        }
    }

    private var sections: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: UseSpacing.majorSection) {
                if !viewModel.makeNow.isEmpty {
                    section(
                        title: "Make Now",
                        systemImage: "flame.fill",
                        analyses: viewModel.makeNow
                    )
                    .accessibilityIdentifier("meals-section-make-now")
                }
                if !viewModel.almostPossible.isEmpty {
                    section(
                        title: "Almost Possible",
                        systemImage: "cart.badge.plus",
                        analyses: viewModel.almostPossible
                    )
                    .accessibilityIdentifier("meals-section-almost-possible")
                }
            }
            .padding(.vertical, UseSpacing.gutter)
        }
    }

    private func section(
        title: String,
        systemImage: String,
        analyses: [RecipeAnalysis]
    ) -> some View {
        VStack(alignment: .leading, spacing: UseSpacing.cardSpacing) {
            Label(title, systemImage: systemImage)
                .font(UseTypography.sectionTitle)
                .foregroundStyle(UseColor.textPrimary)
                .accessibilityAddTraits(.isHeader)
                .padding(.horizontal, UseSpacing.gutter)

            if dynamicTypeSize.isAccessibilitySize {
                LazyVStack(spacing: UseSpacing.cardSpacing) {
                    recipeCards(analyses)
                }
                .padding(.horizontal, UseSpacing.gutter)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(alignment: .top, spacing: UseSpacing.cardSpacing) {
                        ForEach(analyses, id: \.recipe.id) { analysis in
                            RecipeCardView(analysis: analysis) { present(analysis) }
                                .containerRelativeFrame(.horizontal) { width, _ in
                                    min(max(1, width - 2 * UseSpacing.gutter), horizontalSizeClass == .regular ? 360 : 300)
                                }
                        }
                    }
                    .padding(.horizontal, UseSpacing.gutter)
                }
            }
        }
    }

    private func recipeCards(_ analyses: [RecipeAnalysis]) -> some View {
        ForEach(analyses, id: \.recipe.id) { analysis in
            RecipeCardView(analysis: analysis) { present(analysis) }
        }
    }

    private func unavailable(_ message: String) -> some View {
        VStack(spacing: UseSpacing.cardSpacing) {
            ContentUnavailableView {
                Label("Recipe ideas unavailable", systemImage: "fork.knife")
            } description: {
                Text(message)
            }
            Button("Try again") {
                Task { await viewModel.retry() }
            }
            .buttonStyle(.borderedProminent)
            .accessibilityIdentifier("meals-retry-button")
        }
        .padding(UseSpacing.gutter)
    }

    private var emptyInventory: some View {
        ContentUnavailableView {
            Label("Add food to get ideas", systemImage: "tray")
        } description: {
            Text("Recipes appear here once your fridge and freezer have a few ingredients to match against.")
        }
    }

    private var noConnections: some View {
        ContentUnavailableView {
            Label("Nothing matches yet", systemImage: "fork.knife")
        } description: {
            Text("Add a few common ingredients — milk, eggs, pasta — and the meal ideas will follow.")
        }
    }

    private func present(_ analysis: RecipeAnalysis) {
        _detail = RecipeDetail(analysis: analysis)
        viewModel.markSuggested(analysis)
    }

    private var detail: Binding<RecipeDetail?> {
        Binding(
            get: { _detail },
            set: { _detail = $0 }
        )
    }

    @State private var _detail: RecipeDetail?
}

/// Identifiable wrapper so `RecipeAnalysis` can drive a sheet.
struct RecipeDetail: Identifiable {
    let analysis: RecipeAnalysis
    var id: String { analysis.recipe.id }
}

#Preview {
    MealsView()
        .environment(AppRouter())
        .environment(\.appEnvironment, AppEnvironment.preview())
        .modelContainer(PreviewStore.previewContainer)
}