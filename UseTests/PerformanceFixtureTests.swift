import Foundation
import Testing
@testable import Use

/// Entirely synthetic, deterministic performance fixtures shared by the
/// portable regression gate and native persistence exercise. No user store,
/// clock, random UUID, network lookup or product barcode is consulted.
@MainActor
enum PerformanceFixture {
    static let now = Date(timeIntervalSince1970: 1_798_390_800)
    static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }
    static let names = ["Eggs", "Butter", "Milk", "Tomatoes", "Onions",
                        "Potatoes", "Cheese", "Bread", "Chicken", "Salt"]
    static let keys = ["egg", "butter", "milk", "tomato", "onion",
                       "potato", "cheese", "bread", "chicken", "salt"]
    static let categories = ["dairy", "vegetables", "meat", "unknown"]

    static func id(_ value: Int) -> UUID {
        UUID(uuidString: "00000000-0000-4000-8000-" + String(format: "%012d", value))!
    }

    static func day(_ offset: Int) -> Date {
        calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: now))!
    }

    static func itemName(_ i: Int) -> String {
        "\(names[i % names.count]) fixture \(String(format: "%04d", i))"
    }

    static func unitIndex(_ i: Int) -> Int { i < 60 ? 0 : i % 4 }
    static func zoneIndex(_ i: Int) -> Int? { i < 60 ? 0 : (i % 7 == 0 ? nil : i % 3) }
    static func unitName(_ i: Int) -> String { "Unit \(i)" }
    static func zoneName(_ i: Int) -> String { "Zone \(i)" }

    static func recommendation(_ i: Int) -> StoredRecommendation {
        let offset: Int?
        switch i % 5 {
        case 0: offset = nil
        case 1: offset = -2
        case 2: offset = 0
        case 3: offset = 2
        default: offset = 6
        }
        let date = offset.map(day)
        return StoredRecommendation(date: date, basis: date == nil ? .requiresReview : .manual,
                                    classification: .quality, needsReview: date == nil)
    }

    static func rows(count: Int) -> [GoingBadRow] {
        (0..<count).map { i in
            GoingBadRow(
                itemID: id(1_000 + i), name: itemName(i),
                projection: FreshnessProjector.project(recommendation(i), now: now, calendar: calendar),
                unitName: unitName(unitIndex(i)), compartmentName: zoneIndex(i).map(zoneName)
            )
        }
    }

    static func recipeItems(count: Int) -> [InventoryItemInput] {
        (0..<count).map { i in
            // Salt packages are explicitly empty. Other packages mix known
            // and unknown quantities to exercise conservative matching.
            let quantity: ItemQuantity? = i % 3 == 0 ? nil
                : ItemQuantity(kind: .mass, value: Decimal(100 + i % 500), unit: "g")
            let fraction: Decimal? = i % names.count == 9 ? 0 : (i % 4 == 0 ? 0.5 : nil)
            return InventoryItemInput(id: id(1_000 + i), name: itemName(i), quantity: quantity,
                                      remainingFraction: fraction, recommendation: recommendation(i))
        }
    }

    static func recipes(count: Int = 30) -> [Recipe] {
        (0..<count).map { i in
            let chosen = [keys[i % 9], keys[(i + 1) % 9], i.isMultiple(of: 2) ? "salt" : "lemon"]
            return Recipe(id: "fixture-\(i)", title: "Synthetic recipe \(i)",
                          ingredients: chosen.map {
                RecipeIngredient(canonicalKey: $0, name: $0,
                                 amount: RecipeAmount(kind: .mass, value: Decimal(75), unit: "g"))
            })
        }
    }

    static func searchEntries(count: Int) -> [InventorySearchEntry] {
        (0..<count).map { i in
            InventorySearchEntry(id: id(1_000 + i), name: itemName(i), brand: "Fixture brand",
                                 categoryID: categories[i % categories.count],
                                 categoryName: categories[i % categories.count],
                                 unitID: id(10 + unitIndex(i)), unitName: unitName(unitIndex(i)),
                                 zoneName: zoneIndex(i).map(zoneName))
        }
    }

    static func historical(count: Int) -> [HistoryEventInput] {
        let reasons: [RemovalReason] = [.used, .thrownAway, .expired, .donated]
        return (0..<count).map { i in
            HistoryEventInput(categoryID: categories[i % categories.count],
                              removalReason: reasons[i % reasons.count], removedAt: day(-(i % 50)))
        }
    }
}

@MainActor
struct PerformanceFixtureTests {
    /// Warm once, then record three monotonic measurements without brittle
    /// absolute cutoffs. The result is a baseline for this exact host/build,
    /// not a device or UI latency claim.
    private func measured<T>(_ label: String, _ operation: () -> T) -> T {
        let warm = operation()
        var samples: [Double] = []
        var result = warm
        let clock = ContinuousClock()
        for _ in 0..<3 {
            let start = clock.now
            result = operation()
            let components = start.duration(to: clock.now).components
            samples.append(Double(components.seconds) * 1_000 + Double(components.attoseconds) / 1e15)
        }
        samples.sort()
        print("USE-PERF \(label): median \(String(format: "%.3f", samples[1])) ms; samples \(samples)")
        return result
    }

    @Test func projectsSortsAndPartitions100And1000Items() {
        for count in [100, 1_000] {
            let sorted = measured("freshness-project-sort n=\(count)") {
                GoingBadSorter.sorted(Array(PerformanceFixture.rows(count: count).reversed()))
            }
            #expect(sorted.count == count)
            guard sorted.count == count else { return }
            #expect(Set(sorted.map(\.id)).count == count)
            for (index, state) in [FreshnessState.requiresReview, .pastRecommendation, .dueToday, .useSoon, .fresh].enumerated() {
                let range = (index * count / 5)..<((index + 1) * count / 5)
                #expect(sorted[range].allSatisfy { $0.projection.state == state })
            }
            #expect(GoingBadSorter.sorted(PerformanceFixture.rows(count: count)) == sorted)
            let review = GoingBadSorter.filtered(sorted, filter: .needsReview)
            #expect(review.count == count / 5)
            #expect(review.allSatisfy { $0.projection.state == .requiresReview })
        }
    }

    @Test func recipeBatchMatchesSingleAnalysisAndNeverCountsEmptySaltAsPresent() {
        let recipes = PerformanceFixture.recipes()
        let hundred = PerformanceFixture.recipeItems(count: 100)
        let batch = measured("recipe-batch recipes=30 n=100") {
            RecipeMatcher.analyses(recipes: recipes, items: hundred, now: PerformanceFixture.now,
                                   calendar: PerformanceFixture.calendar)
        }
        let singles = recipes.map {
            RecipeMatcher.analysis(recipe: $0, items: hundred, now: PerformanceFixture.now,
                                   calendar: PerformanceFixture.calendar)
        }
        #expect(batch == singles)
        for analysis in batch {
            #expect(analysis.ingredientMatches.count == 3)
            #expect(analysis.ingredientMatches.last?.availability == .missing)
        }
        let thousand = PerformanceFixture.recipeItems(count: 1_000)
        let stress = measured("recipe-batch recipes=30 n=1000") {
            RecipeMatcher.analyses(recipes: recipes, items: thousand, now: PerformanceFixture.now,
                                   calendar: PerformanceFixture.calendar)
        }
        #expect(stress.map(\.recipe.id) == recipes.map(\.id))
        #expect(stress.allSatisfy { $0.ingredientMatches.last?.availability == .missing })
        #expect(RecipeMatcher.rankMakeNow(stress).isEmpty)
    }

    @Test func inventorySearchPreservesAllIDsAndExactFilterCountsAtScale() {
        let entries = PerformanceFixture.searchEntries(count: 1_000)
        let all = measured("inventory-sort n=1000") {
            InventorySearch.results(Array(entries.reversed()), filter: InventorySearchFilter())
        }
        #expect(all.count == entries.count)
        #expect(Set(all.map(\.id)) == Set(entries.map(\.id)))
        #expect(all == InventorySearch.results(entries, filter: InventorySearchFilter()))
        var filter = InventorySearchFilter()
        filter.text = "Milk"
        let milkFilter = filter
        let milk = measured("inventory-search Milk n=1000") {
            InventorySearch.results(entries, filter: milkFilter)
        }
        #expect(milk.count == 100)
        #expect(milk.allSatisfy { $0.name.hasPrefix("Milk") })
        filter.unitID = PerformanceFixture.id(10)
        filter.unassignedOnly = true
        let constrained = InventorySearch.results(entries, filter: filter)
        let expected = entries.filter {
            $0.name.hasPrefix("Milk") && $0.unitID == filter.unitID && $0.zoneName == nil
        }
        #expect(Set(constrained.map(\.id)) == Set(expected.map(\.id)))
    }

    @Test func aggregates900HistoryPlus100ActiveWithoutCountingDonationsAsWaste() {
        let active = PerformanceFixture.rows(count: 100)
        let events = PerformanceFixture.historical(count: 900)
        #expect(active.count + events.count == 1_000)
        let stats = measured("insights history=900") {
            InsightsCalculator.calculate(events: events, now: PerformanceFixture.now, calendar: PerformanceFixture.calendar)
        }
        #expect(stats.usedCount == 225)
        #expect(stats.thrownAwayCount == 225)
        #expect(stats.expiredCount == 225)
        #expect(stats.donatedCount == 225)
        #expect(stats.wastedCount == 450)
        #expect(stats.usedFraction == 1.0 / 3.0)
    }
}
