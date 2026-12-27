//
//  FoodCatalog.swift
//  Use
//
//  Created by Use project contributors on 05/08/2026.
//

import Foundation

/// Lightweight generic food categories for manual entry. No camera or
/// provider is required; "unknown" is the fallback category.
/// See `docs/PRD_V1.md` section 6.
struct FoodCategory: Identifiable, Hashable, Sendable {
    /// Persisted as `FoodItemRecord.normalizedCategoryID`.
    let id: String
    let title: String
    let systemImage: String
}

enum FoodCatalog {
    static let unknown = FoodCategory(id: "unknown", title: "Other", systemImage: "questionmark.circle")

    static let categories: [FoodCategory] = [
        FoodCategory(id: "dairy", title: "Dairy", systemImage: "milk"),
        FoodCategory(id: "meat", title: "Meat", systemImage: "frying.pan"),
        FoodCategory(id: "fish", title: "Fish", systemImage: "fish"),
        FoodCategory(id: "vegetables", title: "Vegetables", systemImage: "carrot"),
        FoodCategory(id: "fruit", title: "Fruit", systemImage: "apple"),
        FoodCategory(id: "bread", title: "Bread & bakery", systemImage: "birthday.cake"),
        FoodCategory(id: "eggs", title: "Eggs", systemImage: "circle.dotted"),
        FoodCategory(id: "leftovers", title: "Leftovers", systemImage: "takeoutbag.and.cup.and.straw"),
        FoodCategory(id: "drinks", title: "Drinks", systemImage: "waterbottle"),
        FoodCategory(id: "frozen", title: "Frozen", systemImage: "snowflake"),
        FoodCategory(id: "sauces", title: "Sauces & spreads", systemImage: "drop"),
        FoodCategory(id: "snacks", title: "Snacks", systemImage: "hand.thumbsup"),
        unknown,
    ]

    static func category(for id: String) -> FoodCategory {
        categories.first { $0.id == id } ?? unknown
    }
}