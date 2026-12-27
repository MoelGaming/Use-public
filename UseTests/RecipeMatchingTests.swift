//
//  RecipeMatchingTests.swift
//  UseTests
//
//  Created by Use project contributors on 08/08/2026.
//

import Foundation
import Testing
@testable import Use

/// Local recipe matching, sections, and ranking from `docs/TEST_PLAN.md`
/// section 2 (Recipe matching). Deterministic offline behavior with a fixed
/// clock: exact coverage, unknown quantity, confirmed insufficiency, missing
/// ingredients, urgent-ingredient priority, recently-suggested penalty, and
/// provider-unavailable handling.
@MainActor
struct RecipeMatchingTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Copenhagen")!
        return calendar
    }()

    private let now = Date(timeIntervalSince1970: 1_752_681_600)

    // MARK: Helpers

    private func day(_ offset: Int) -> Date {
        calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: now))!
    }

    private func quantity(_ kind: QuantityKind, _ value: Double, _ unit: String? = nil) -> ItemQuantity {
        ItemQuantity(kind: kind, value: Decimal(string: String(value))!, unit: unit)
    }

    private func item(
        name: String,
        quantity: ItemQuantity? = nil,
        remainingFraction: Decimal? = nil,
        date: Date? = nil,
        needsReview: Bool = false
    ) -> InventoryItemInput {
        InventoryItemInput(
            id: UUID(),
            name: name,
            quantity: quantity,
            remainingFraction: remainingFraction,
            recommendation: StoredRecommendation(
                date: date,
                basis: date == nil && !needsReview ? .categoryEstimate : .requiresReview,
                classification: .quality,
                needsReview: needsReview
            )
        )
    }

    private func amount(_ kind: QuantityKind, _ value: Double, _ unit: String? = nil) -> RecipeAmount {
        RecipeAmount(kind: kind, value: value, unit: unit)
    }

    private func recipe(
        id: String,
        title: String = "Recipe",
        ingredients: [RecipeIngredient]
    ) -> Recipe {
        Recipe(id: id, title: title, ingredients: ingredients)
    }

    private func key(_ name: String, amount: RecipeAmount? = nil) -> RecipeIngredient {
        RecipeIngredient(canonicalKey: name, name: name, amount: amount)
    }

    private func analyze(
        _ recipe: Recipe,
        items: [InventoryItemInput]
    ) -> RecipeAnalysis {
        RecipeMatcher.analysis(recipe: recipe, items: items, now: now, calendar: calendar)
    }

    // MARK: Sections and coverage

    @Test func exactCoverageIsMakeNow() {
        let recipe = recipe(id: "r", ingredients: [
            key("egg", amount: amount(.count, 2)),
            key("butter", amount: amount(.mass, 10, "g")),
            key("salt", amount: nil),
        ])
        let analysis = analyze(recipe, items: [
            item(name: "Eggs", quantity: quantity(.count, 6)),
            item(name: "Smør", quantity: quantity(.mass, 250, "g")),
            item(name: "Salt", quantity: nil),
        ])

        #expect(RecipeMatcher.section(for: analysis) == .makeNow)
        #expect(analysis.canMakeNow)
        #expect(analysis.presentCount == 3)
        #expect(analysis.totalIngredientCount == 3)
        #expect(analysis.missingCount == 0)
        #expect(analysis.uncertainCount == 0)
    }

    @Test func unknownQuantityStaysMakeNowWithCautiousMarker() {
        // PRD-QTY-003: unknown quantity is not sufficiency, but it is also not
        // a hard blocker; the recipe stays in Make Now with an explicit marker.
        let analysis = analyze(
            recipe(id: "r", ingredients: [key("egg", amount: amount(.count, 2))]),
            items: [item(name: "Eggs", quantity: nil)]
        )

        #expect(RecipeMatcher.section(for: analysis) == .makeNow)
        #expect(analysis.canMakeNow)
        #expect(analysis.uncertainCount == 1)
        #expect(analysis.presentCount == 1)
        #expect(analysis.ingredientMatches.first?.availability == .uncertainQuantity)
    }

    @Test func confirmedInsufficientQuantityBlocksMakeNow() {
        let analysis = analyze(
            recipe(id: "r", ingredients: [
                key("egg", amount: amount(.count, 2)),
                key("butter", amount: amount(.mass, 10, "g")),
            ]),
            items: [
                item(name: "Eggs", quantity: quantity(.count, 1)),
                item(name: "Butter", quantity: quantity(.mass, 250, "g")),
            ]
        )

// Butter suffices, eggs are confirmed-short → Almost Possible.
        #expect(RecipeMatcher.section(for: analysis) == .almostPossible)
        #expect(!analysis.canMakeNow)
        #expect(analysis.presentCount == 1)
        #expect(analysis.insufficientCount == 1)
    }

    @Test func emptyPackageIsNeverAnAvailableIngredient() {
        let empty = item(name: "Eggs", quantity: quantity(.count, 8), remainingFraction: 0)
        let quantified = analyze(recipe(id: "r", ingredients: [key("egg", amount: amount(.count, 2))]),
                                 items: [empty])
        let unquantified = analyze(recipe(id: "r", ingredients: [key("egg")]), items: [empty])
        #expect(quantified.missingCount == 1)
        #expect(unquantified.missingCount == 1)
        #expect(!quantified.canMakeNow)
    }

    @Test func invalidLegacyRemainingFractionIsUncertain() {
        let analysis = analyze(recipe(id: "r", ingredients: [key("egg", amount: amount(.count, 2))]),
                               items: [item(name: "Eggs", quantity: quantity(.count, 8), remainingFraction: 2)])
        #expect(analysis.uncertainCount == 1)
    }

    @Test func aggregateUsesRecipeUnitNotDoubleScaledBase() {
        let r = recipe(id: "r", ingredients: [key("butter", amount: amount(.mass, 1, "kg"))])
        let enough = analyze(r, items: [item(name: "Butter", quantity: quantity(.mass, 0.6, "kg")),
                                        item(name: "Smør", quantity: quantity(.mass, 450, "g"))])
        let short = analyze(r, items: [item(name: "Butter", quantity: quantity(.mass, 0.3, "kg")),
                                       item(name: "Smør", quantity: quantity(.mass, 450, "g"))])
        #expect(enough.canMakeNow)
        #expect(short.insufficientCount == 1)
    }

    @Test func batchMatchesSingleAnalysisForLargeSyntheticInventory() {
        let catalogue = MockRecipeCatalog.recipes
        let inventory = (0..<1_000).map { index in
            item(name: index.isMultiple(of: 3) ? "Eggs" : "Butter",
                 quantity: index.isMultiple(of: 3) ? quantity(.count, 1) : quantity(.mass, 1, "g"))
        }
        let batch = RecipeMatcher.analyses(recipes: catalogue, items: inventory, now: now, calendar: calendar)
        #expect(batch == catalogue.map { analyze($0, items: inventory) })
    }

    @Test func massAndVolumeAreNeverSilentlyComparable() {
        let analysis = analyze(
            recipe(id: "r", ingredients: [key("butter", amount: amount(.mass, 200, "g"))]),
            items: [item(name: "Smør", quantity: quantity(.volume, 200, "ml"))]
        )

        // A 200 ml "smør" cannot be confirmed as 200 g → cautious marker.
        #expect(analysis.ingredientMatches.first?.availability == .uncertainQuantity)
        #expect(analysis.uncertainCount == 1)
        #expect(analysis.missingCount == 0)
    }

    @Test func unknownUnitForcesUncertaintyNotSufficiency() {
        let analysis = analyze(
            recipe(id: "r", ingredients: [key("milk", amount: amount(.volume, 200, "ml"))]),
            items: [item(name: "Mælk", quantity: ItemQuantity(kind: .volume, value: 2000, unit: "blob"))]
        )
        #expect(analysis.ingredientMatches.first?.availability == .uncertainQuantity)
    }

    @Test func sameKindUnitConversionComparesCorrectly() {
        // 1 kg potatoes cover a 500 g requirement.
        let enough = analyze(
            recipe(id: "r", ingredients: [key("potato", amount: amount(.mass, 500, "g"))]),
            items: [item(name: "Kartofler", quantity: quantity(.mass, 1, "kg"))]
        )
        #expect(enough.ingredientMatches.first?.availability == .satisfied)

        // 3 dl milk covers 200 ml? No: 3 dl = 300 ml ≥ 200 ml → satisfied.
        let milk = analyze(
            recipe(id: "r", ingredients: [key("milk", amount: amount(.volume, 200, "ml"))]),
            items: [item(name: "Mælk", quantity: quantity(.volume, 3, "dl"))]
        )
        #expect(milk.ingredientMatches.first?.availability == .satisfied)

        // 100 g potatoes do not cover 500 g.
        let short = analyze(
            recipe(id: "r", ingredients: [key("potato", amount: amount(.mass, 500, "g"))]),
            items: [item(name: "Kartofler", quantity: quantity(.mass, 100, "g"))]
        )
        #expect(short.ingredientMatches.first?.availability == .insufficient)
    }

    @Test func matchingItemsAggregateTowardTheRequirement() {
        // Two 250 g milks satisfy a 500 ml request.
        let analysis = analyze(
            recipe(id: "r", ingredients: [key("milk", amount: amount(.volume, 500, "ml"))]),
            items: [
                item(name: "Letmælk", quantity: quantity(.volume, 250, "ml")),
                item(name: "Sødmælk", quantity: quantity(.volume, 250, "ml")),
            ]
        )
        #expect(analysis.ingredientMatches.first?.availability == .satisfied)
    }

    @Test func aggregationRespectsUnknownMembers() {
        // One quantified-but-short item + one unquantified item → uncertain,
        // never falsely insufficient.
        let analysis = analyze(
            recipe(id: "r", ingredients: [key("milk", amount: amount(.volume, 500, "ml"))]),
            items: [
                item(name: "Letmælk", quantity: quantity(.volume, 100, "ml")),
                item(name: "Sødmælk", quantity: nil),
            ]
        )
        #expect(analysis.ingredientMatches.first?.availability == .uncertainQuantity)
        #expect(analysis.uncertainCount == 1)
    }

    @Test func missingIngredientIsExplicitAndDemotesToAlmostPossible() {
        let analysis = analyze(
            recipe(id: "r", ingredients: [
                key("milk", amount: nil),
                key("pasta", amount: amount(.mass, 200, "g")),
                key("tomato", amount: nil),
            ]),
            items: [
                item(name: "Mælk", quantity: nil),
                item(name: "Pasta", quantity: quantity(.mass, 500, "g")),
            ]
        )

        #expect(analysis.missingCount == 1)
        let missing = analysis.ingredientMatches.first { $0.availability == .missing }
        #expect(missing?.ingredient.canonicalKey == "tomato")
        #expect(RecipeMatcher.section(for: analysis) == .almostPossible)
    }

    @Test func recipeWithNoInventoryConnectionIsHidden() {
        let analysis = analyze(
            recipe(id: "r", ingredients: [
                key("salmon", amount: nil),
                key("rice", amount: nil),
            ]),
            items: [item(name: "Milk", quantity: quantity(.count, 1))]
        )

        #expect(analysis.presentCount == 0)
        #expect(RecipeMatcher.section(for: analysis) == .unrelated)
    }

    // MARK: Ranking

    @Test func urgentIngredientsRankAboveFreshRecipes() {
        // Recipe A uses an item that is past its recommendation date.
        let urgentRecipe = recipe(id: "a", title: "Alpacca", ingredients: [
            key("egg", amount: amount(.count, 2)),
        ])
        let freshRecipe = recipe(id: "b", title: "Bright", ingredients: [
            key("egg", amount: amount(.count, 2)),
        ])

        let a = analyze(urgentRecipe, items: [item(name: "Eggs", quantity: quantity(.count, 6), date: day(-3))])
        let b = analyze(freshRecipe, items: [item(name: "Eggs", quantity: quantity(.count, 6), date: day(10))])

        let ranked = RecipeMatcher.rankMakeNow([b, a])
        #expect(ranked.map(\.recipe.id) == ["a", "b"])
    }

    @Test func earliestUrgentDateBreaksTies() {
        let a = analyze(
            recipe(id: "a", title: "A", ingredients: [key("egg", amount: nil)]),
            items: [item(name: "Eggs", quantity: nil, date: day(-1))]
        )
        let b = analyze(
            recipe(id: "b", title: "B", ingredients: [key("egg", amount: nil)]),
            items: [item(name: "Eggs", quantity: nil, date: day(-5))]
        )

        let placed = RecipeMatcher.rankMakeNow([a, b])
        #expect(placed.map(\.recipe.id) == ["b", "a"])
    }

    @Test func recentlySuggestedRecipeIsDemoted() {
        let a = analyze(
            recipe(id: "a", title: "Aa", ingredients: [key("egg", amount: nil)]),
            items: [item(name: "Eggs", quantity: nil, date: day(3))]
        )
        let b = analyze(
            recipe(id: "b", title: "Bb", ingredients: [key("egg", amount: nil)]),
            items: [item(name: "Eggs", quantity: nil, date: day(3))]
        )

        // Without the penalty determinism gives the title order.
        let plain = RecipeMatcher.rankMakeNow([b, a])
        #expect(plain.map(\.recipe.id) == ["a", "b"])

        // Having just suggested "A" puts "B" first.
        let demoted = RecipeMatcher.rankMakeNow([b, a], recentlySuggested: ["a"])
        #expect(demoted.map(\.recipe.id) == ["b", "a"])
    }

    @Test func almostPossiblePrefersCloserRecipes() {
        let twoMissing = analyze(
            recipe(id: "two", title: "Two", ingredients: [
                key("egg", amount: nil),
                key("milk", amount: nil),
                key("tomato", amount: nil),
            ]),
            items: [item(name: "Eggs", quantity: nil)]
        )
        let oneMissing = analyze(
            recipe(id: "one", title: "One", ingredients: [
                key("egg", amount: nil),
                key("tomato", amount: nil),
            ]),
            items: [item(name: "Eggs", quantity: nil)]
        )

        let placed = RecipeMatcher.rankAlmostPossible([twoMissing, oneMissing])
        #expect(placed.map(\.recipe.id) == ["one", "two"])
    }

    @Test func rankingIsDeterministic() {
        let analyses = (0..<6).map { index in
            analyze(
                recipe(id: "r\(index)", title: "Recipe \(index)", ingredients: [
                    key("egg", amount: nil),
                ]),
                items: [item(name: "Eggs", quantity: nil, date: day(3))]
            )
        }
        let first = RecipeMatcher.rankMakeNow(analyses).map(\.recipe.id)
        let second = RecipeMatcher.rankMakeNow(analyses.shuffled()).map(\.recipe.id)
        #expect(first == second)
    }

    @Test func successfulRetryMatchesInventoryWithoutAnotherUpdate() async {
        let recovered = recipe(id: "retry-eggs", ingredients: [key("egg", amount: nil)])
        let provider = RetryTestRecipeProvider(recipe: recovered)
        let viewModel = MealsViewModel(service: RecipeService(provider: provider))
        await viewModel.update(items: [item(name: "Eggs")], now: now, calendar: calendar)
        guard case .unavailable = viewModel.loadState else {
            Issue.record("Expected initial provider failure")
            return
        }
        await viewModel.retry()
        #expect(viewModel.loadState == .loaded)
        #expect(viewModel.makeNow.map(\.recipe.id) == ["retry-eggs"])
    }
}

@MainActor
private final class RetryTestRecipeProvider: RecipeProvider {
    private let recipe: Recipe
    private var failNext = true

    init(recipe: Recipe) {
        self.recipe = recipe
    }

    func fetchRecipes() async throws -> [Recipe] {
        if failNext {
            failNext = false
            throw FailingRecipeProvider.Unavailable()
        }
        return [recipe]
    }
}
