/// Stable bundled-art identities. Unknown recipe IDs deliberately use the
/// neutral plate instead of suggesting an unrelated food.
enum RecipeIllustrationKind: String, CaseIterable, Sendable {
    case eggs, tomatoPasta, meatballs, mashedPotatoes, chickenRice, stirFry
    case mushroomPasta, tunaSalad, salmon, curry, soup, omelette, neutral

    init(recipeID: String) {
        switch recipeID {
        case "scrambled-eggs", "mock-scrambled-eggs": self = .eggs
        case "pasta-al-pomodoro", "mock-tomato-pasta": self = .tomatoPasta
        case "frikadeller": self = .meatballs
        case "kartoffelmos": self = .mashedPotatoes
        case "chicken-and-rice": self = .chickenRice
        case "vegetable-stir-fry": self = .stirFry
        case "creamy-mushroom-pasta": self = .mushroomPasta
        case "tuna-pasta-salad": self = .tunaSalad
        case "salmon-with-potatoes": self = .salmon
        case "chickpea-curry": self = .curry
        case "tomato-soup": self = .soup
        case "cheese-omelette": self = .omelette
        default: self = .neutral
        }
    }
}
