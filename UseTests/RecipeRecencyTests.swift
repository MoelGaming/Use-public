import Foundation
import Testing
@testable import Use

@MainActor
struct RecipeRecencyTests {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    @Test func roundtripAndExpiry() throws {
        var record = RecipeRecency()
        record.mark("eggs", now: now, knownIDs: ["eggs"])
        let data = try JSONEncoder().encode(record)
        var again = RecipeRecency.decode(data)
        #expect(again.ids == ["eggs"])
        again.prune(now: now.addingTimeInterval(15 * 86_400), knownIDs: ["eggs"])
        #expect(again.ids.isEmpty)
    }

    @Test func boundsAndUnknownIdentifiers() {
        var record = RecipeRecency()
        let known = Set((0..<50).map { "recipe-\($0)" })
        for i in 0..<50 {
            record.mark("recipe-\(i)", now: now.addingTimeInterval(Double(i)), knownIDs: known)
        }
        #expect(record.ids.count == 32)
        #expect(record.ids.contains("recipe-49"))
        #expect(!record.ids.contains("recipe-0"))
        record.mark("unknown", now: now.addingTimeInterval(50), knownIDs: known)
        #expect(!record.ids.contains("unknown"))
        record.prune(now: now, knownIDs: known)
        #expect(record.ids.isEmpty)
    }

    @Test func malformedAndUnknownVersionsFailEmpty() {
        #expect(RecipeRecency.decode(Data("not-json".utf8)).ids.isEmpty)
        #expect(RecipeRecency.decode(Data("{\"version\":2,\"entries\":{\"eggs\":0}}".utf8)).ids.isEmpty)
        #expect(RecipeRecency.decode(Data(repeating: 65, count: 16_385)).ids.isEmpty)
    }

    @Test func originalIllustrationsCoverAllBundledRecipes() {
        let ids = ["scrambled-eggs", "pasta-al-pomodoro", "frikadeller", "kartoffelmos",
                   "chicken-and-rice", "vegetable-stir-fry", "creamy-mushroom-pasta",
                   "tuna-pasta-salad", "salmon-with-potatoes", "chickpea-curry",
                   "tomato-soup", "cheese-omelette"]
        let kinds = ids.map(RecipeIllustrationKind.init(recipeID:))
        #expect(Set(kinds.map(\.rawValue)).count == 12)
        #expect(!kinds.contains(.neutral))
        #expect(RecipeIllustrationKind(recipeID: "unknown") == .neutral)
    }
}
