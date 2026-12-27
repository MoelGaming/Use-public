//
//  IngredientNormalizer.swift
//  Use
//
//  Created by Use project contributors on 08/08/2026.
//

import Foundation

/// Canonical ingredient registry entry. `key` is the stable matching identity
/// authored by bundled recipes; `aliases` are the EN and DA names a user might
/// type for an inventory item.
struct IngredientEntry: Equatable, Sendable {
    let key: String
    let displayName: String
    let aliases: [String]
}

/// Normalizes free-text inventory item names down to canonical ingredient
/// keys so recipes can be matched locally without understanding every brand.
///
/// Matching is deterministic and locale-independent:
/// - the name is split into letters-only tokens;
/// - tokens are case-folded and unaccented;
/// - a token matches when it equals an alias or the English-singular form of
///   an alias ("onions" → "onion").
///
/// Unregistered names return `nil` and never match a recipe ingredient; they
/// are shown neutrally rather than guessed at.
enum IngredientNormalizer {

    static func canonicalKey(for name: String) -> String? {
        let tokens = fold(name)
        guard !tokens.isEmpty else { return nil }

        for entry in IngredientRegistry.entries where entry.matches(tokens: tokens) {
            return entry.key
        }
        return nil
    }

    static func displayName(for key: String) -> String? {
        IngredientRegistry.entry(for: key)?.displayName
    }

    static func isRegistered(_ key: String) -> Bool {
        IngredientRegistry.entry(for: key) != nil
    }

    /// Case-folds and unaccents a string into its letters-only tokens. Used by
    /// both name and alias matching so multi-word phrases ("minced beef")
    /// compare on the same token basis.
    static func fold(_ value: String) -> [String] {
        value
            .lowercased()
            .folding(options: [.diacriticInsensitive], locale: nil)
            .split(whereSeparator: { !$0.isLetter })
            .map(String.init)
    }
}

private extension IngredientEntry {
    /// One token-by-token match rule against the folded token list. A
    /// multi-word alias matches as a contiguous token run so "minced beef"
    /// resolves to the minced-beef entry rather than the single-token "beef".
    func matches(tokens: [String]) -> Bool {
        for alias in aliases {
            let aliasTokens = IngredientNormalizer.fold(alias)
            guard let first = aliasTokens.first else { continue }
            if aliasTokens.count == 1 {
                if tokens.contains(first) { return true }
                let singular = singularized(first)
                if singular != first, tokens.contains(singular) { return true }
            } else if containsRun(aliasTokens, in: tokens) {
                return true
            }
        }
        return false
    }

    private func containsRun(_ run: [String], in tokens: [String]) -> Bool {
        guard run.count <= tokens.count else { return false }
        for start in 0...(tokens.count - run.count)
        where Array(tokens[start..<(start + run.count)]) == run {
            return true
        }
        return false
    }

    /// English plural → singular ("onions" → "onion"). Singular is only ever
    /// used as an alias variant; Danish plural forms are listed explicitly.
    private func singularized(_ word: String) -> String {
        guard word.count > 3, word.hasSuffix("es") else { return word }
        return String(word.dropLast(2))
    }
}

/// Curated alias registry. Every canonical key used by the bundled recipe
/// content must exist here; the bundled provider validates that at load time.
enum IngredientRegistry {
    static func entry(for key: String) -> IngredientEntry? {
        entriesByKey[key]
    }

    static let entriesByKey: [String: IngredientEntry] = Dictionary(
        uniqueKeysWithValues: entries.map { ($0.key, $0) }
    )

    static let entries: [IngredientEntry] = [
        IngredientEntry(key: "milk", displayName: "Milk", aliases: ["milk", "maelk", "mælk", "melk", "skummetmælk", "letmælk", "helmælk", "sødmælk", "sodmaelk", "whole milk"]),
        IngredientEntry(key: "butter", displayName: "Butter", aliases: ["butter", "smør", "smoer"]),
        IngredientEntry(key: "cream", displayName: "Cream", aliases: ["cream", "fløde", "flode", "piskefløde", "cooking cream"]),
        IngredientEntry(key: "yogurt", displayName: "Yoghurt", aliases: ["yogurt", "yoghurt", "a38", "a-38", "skyr"]),
        IngredientEntry(key: "cheese", displayName: "Cheese", aliases: ["cheese", "ost", "cheddar", "parmesan", "mozzarella", "revet ost"]),
        IngredientEntry(key: "egg", displayName: "Eggs", aliases: ["egg", "eggs", "æg", "aeg"]),
        IngredientEntry(key: "flour", displayName: "Flour", aliases: ["flour", "mel", "hvedemel"]),
        IngredientEntry(key: "sugar", displayName: "Sugar", aliases: ["sugar", "sukker"]),
        IngredientEntry(key: "rice", displayName: "Rice", aliases: ["rice", "ris", "basmati", "jasminris"]),
        IngredientEntry(key: "pasta", displayName: "Pasta", aliases: ["pasta", "spaghetti", "penne", "fusilli", "nudler", "noodles"]),
        IngredientEntry(key: "oat", displayName: "Oats", aliases: ["oats", "oat", "havregryn"]),
        IngredientEntry(key: "potato", displayName: "Potatoes", aliases: ["potato", "potatoes", "kartoffel", "kartofler"]),
        IngredientEntry(key: "onion", displayName: "Onion", aliases: ["onion", "onions", "løg", "log", "løg"]),
        IngredientEntry(key: "garlic", displayName: "Garlic", aliases: ["garlic", "hvidløg", "hvidlog"]),
        IngredientEntry(key: "tomato", displayName: "Tomatoes", aliases: ["tomato", "tomatoes", "tomat", "tomater", "cherry tomato", "passata", "crushed tomato"]),
        IngredientEntry(key: "bell pepper", displayName: "Peppers", aliases: ["bell pepper", "peppers", "peberfrugt", "paprika"]),
        IngredientEntry(key: "chili", displayName: "Chilli", aliases: ["chili", "chilli", "chilies", "chilipeber"]),
        IngredientEntry(key: "carrot", displayName: "Carrots", aliases: ["carrot", "carrots", "gulerod", "gulerødder", "guleroder"]),
        IngredientEntry(key: "broccoli", displayName: "Broccoli", aliases: ["broccoli"]),
        IngredientEntry(key: "beans", displayName: "Beans", aliases: ["beans", "bean", "bønner", "bonner", "grønne bønner"]),
        IngredientEntry(key: "chickpea", displayName: "Chickpeas", aliases: ["chickpea", "chickpeas", "kikærter", "kikaerter", "garbanzo"]),
        IngredientEntry(key: "lentil", displayName: "Lentils", aliases: ["lentil", "lentils", "linser", "red lentils"]),
        IngredientEntry(key: "corn", displayName: "Corn", aliases: ["corn", "maize", "majs", "sweetcorn"]),
        IngredientEntry(key: "mushroom", displayName: "Mushrooms", aliases: ["mushroom", "mushrooms", "svamp", "svampe", "champignon"]),
        IngredientEntry(key: "minced", displayName: "Minced beef", aliases: ["minced beef", "ground beef", "hakkefars", "hakkekød", "hakkekoed", "kødfars", "koedfars"]),
        IngredientEntry(key: "chicken", displayName: "Chicken", aliases: ["chicken", "kylling", "chicken breast", "kyllingebryst"]),
        IngredientEntry(key: "bacon", displayName: "Bacon", aliases: ["bacon"]),
        IngredientEntry(key: "sausage", displayName: "Sausages", aliases: ["sausage", "sausages", "pølse", "polse", "medister"]),
        IngredientEntry(key: "salmon", displayName: "Salmon", aliases: ["salmon", "laks"]),
        IngredientEntry(key: "tuna", displayName: "Tuna", aliases: ["tuna", "tun", "tonfisk"]),
        IngredientEntry(key: "beef", displayName: "Beef", aliases: ["beef", "oksekød", "oksekoed", "ribeye"]),
        IngredientEntry(key: "pork", displayName: "Pork", aliases: ["pork", "svinekød", "svinekoed", "flæsk", "flaesk"]),
        IngredientEntry(key: "olive oil", displayName: "Olive oil", aliases: ["olive oil", "olivenolie", "extra virgin olive oil"]),
        IngredientEntry(key: "oil", displayName: "Oil", aliases: ["oil", "olie", "vegetable oil", "rapsoile"]),
        IngredientEntry(key: "vinegar", displayName: "Vinegar", aliases: ["vinegar", "eddike", "eddikesyre"]),
        IngredientEntry(key: "soy sauce", displayName: "Soy sauce", aliases: ["soy sauce", "soya", "sojasovs"]),
        IngredientEntry(key: "stock", displayName: "Stock", aliases: ["stock", "bouillon", "fond", "broth", "hønsebouillon", "chicken stock"]),
        IngredientEntry(key: "herbs", displayName: "Fresh herbs", aliases: ["herbs", "parsley", "basil", "dill", "persille", "koriander"]),
        IngredientEntry(key: "lemon", displayName: "Lemon", aliases: ["lemon", "citron", "lime"]),
        IngredientEntry(key: "salt", displayName: "Salt", aliases: ["salt", "table salt", "sea salt"]),
        IngredientEntry(key: "black pepper", displayName: "Black pepper", aliases: ["black pepper", "peber", "peppercorns"]),
        IngredientEntry(key: "ketchup", displayName: "Ketchup", aliases: ["ketchup"]),
        IngredientEntry(key: "mustard", displayName: "Mustard", aliases: ["mustard", "sennep", "dijon"]),
        IngredientEntry(key: "yeast", displayName: "Yeast", aliases: ["yeast", "gaer", "gær", "baking yeast"]),
        IngredientEntry(key: "bread", displayName: "Bread", aliases: ["bread", "brød", "brod", "toast", "loaf"]),
        IngredientEntry(key: "jam", displayName: "Jam", aliases: ["jam", "marmelade", "syltetøj", "syltetoj"]),
        IngredientEntry(key: "chocolate", displayName: "Chocolate", aliases: ["chocolate", "chokolade", "cocoa"]),
        IngredientEntry(key: "honey", displayName: "Honey", aliases: ["honey", "honning"]),
        IngredientEntry(key: "nuts", displayName: "Nuts", aliases: ["nuts", "almond", "almonds", "hazelnuts", "walnuts", "peanuts", "nødder", "nodder"]),
        IngredientEntry(key: "breadcrumbs", displayName: "Breadcrumbs", aliases: ["breadcrumbs", "rasp", "panko"]),
        IngredientEntry(key: "cucumber", displayName: "Cucumber", aliases: ["cucumber", "agurk"]),
        IngredientEntry(key: "spinach", displayName: "Spinach", aliases: ["spinach", "spinat"]),
        IngredientEntry(key: "avocado", displayName: "Avocado", aliases: ["avocado", "avokado"]),
    ]
}