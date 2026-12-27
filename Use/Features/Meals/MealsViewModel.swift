//
//  MealsViewModel.swift
//  Use
//
//  Created by Use project contributors on 08/08/2026.
//

import Foundation
import Observation

/// Load and match state for the Meals tab. Matching itself lives in the pure
/// `RecipeMatcher`; this object only wires provider results and inventory
/// inputs together (PRD-REC-001).
@MainActor
@Observable
final class MealsViewModel {
    enum LoadState: Equatable, Sendable {
        case idle
        case loading
        case loaded
        case unavailable(String)
    }

    private(set) var loadState: LoadState = .idle
    private(set) var makeNow: [RecipeAnalysis] = []
    private(set) var almostPossible: [RecipeAnalysis] = []
    /// Recently opened recipes, kept locally for a bounded 14-day period
    /// when a preferences store is injected.
    private(set) var recentlySuggested: Set<String> = []

    private var service: RecipeService?
    private var recency = RecipeRecency()
    private var recencyDefaults: UserDefaults?
    private var recipes: [Recipe] = []
    private var analyses: [RecipeAnalysis] = []
    private var latestInput: (items: [InventoryItemInput], now: Date, calendar: Calendar)?

    init(service: RecipeService?) {
        self.service = service
    }

    /// Injects the environment-provided service the first time the view
    /// becomes available; a no-op afterwards so previews stay stable.
    func setService(_ service: RecipeService?) {
        guard self.service == nil else { return }
        self.service = service
    }

    /// Inject the same isolated/local defaults as Settings. A missing or
    /// unreadable preference is simply an empty recency list.
    func setRecencyDefaults(_ defaults: UserDefaults?) {
        guard recencyDefaults == nil, let defaults else { return }
        recencyDefaults = defaults
        recency = RecipeRecency.decode(defaults.data(forKey: RecipeRecency.key))
    }

    /// Loads content once and recomputes the suggestions for the given
    /// inventory snapshot. Provider failures surface as a graceful
    /// unavailable state; matching never writes to inventory.
    func update(
        items: [InventoryItemInput],
        now: Date,
        calendar: Calendar
    ) async {
        latestInput = (items, now, calendar)
        // When an input changes during a load, the in-flight response will
        // match the most recent inventory instead of launching another fetch.
        guard loadState != .loading else { return }
        if recipes.isEmpty {
            await load()
        }
        matchLatestInput()
    }

    /// Records that a recipe was shown so the session penalty demotes it in
    /// later suggestions.
    func markSuggested(_ analysis: RecipeAnalysis) {
        guard let input = latestInput else { return }
        recency.mark(analysis.recipe.id, now: input.now, knownIDs: Set(recipes.map(\.id)))
        recentlySuggested = recency.ids
        persistRecency()
        rerank()
    }

    func retry() async {
        guard latestInput != nil, loadState != .loading else { return }
        recipes = []
        loadState = .idle
        await load()
        matchLatestInput()
    }

    // MARK: Private

    private func matchLatestInput() {
        guard loadState == .loaded, let input = latestInput else { return }
        recency.prune(now: input.now, knownIDs: Set(recipes.map(\.id)))
        recentlySuggested = recency.ids
        persistRecency()
        analyses = RecipeMatcher.analyses(recipes: recipes, items: input.items,
                                          now: input.now, calendar: input.calendar)
        rerank()
    }

    private func load() async {
        guard let service else {
            loadState = .unavailable("Recipe ideas are unavailable right now.")
            return
        }
        loadState = .loading
        do {
            recipes = try await service.fetchRecipes()
            loadState = .loaded
        } catch {
            let message = (error as? UseError)?.errorDescription ?? error.localizedDescription
            loadState = .unavailable(message)
        }
    }

    private func persistRecency() {
        guard let defaults = recencyDefaults,
              let data = try? JSONEncoder().encode(recency) else { return }
        defaults.set(data, forKey: RecipeRecency.key)
    }

    private func rerank() {
        makeNow = RecipeMatcher.rankMakeNow(analyses, recentlySuggested: recentlySuggested)
        almostPossible = RecipeMatcher.rankAlmostPossible(analyses, recentlySuggested: recentlySuggested)
    }
}