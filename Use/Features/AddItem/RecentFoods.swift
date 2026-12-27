//
//  RecentFoods.swift
//  Use
//
//  Created by Use project contributors on 05/08/2026.
//

import Foundation
import SwiftData

/// A reusable suggestion for manual entry: an item name the user added
/// before, with its last known category.
struct RecentFoodSuggestion: Identifiable, Equatable {
    let id: UUID
    let genericName: String
    let categoryID: String
    let lastUsedAt: Date
    let useCount: Int
}

/// Source of recent and frequent food types. Protocol so previews and tests
/// can substitute a fake. See `docs/PRD_V1.md` PRD-ADD-004.
@MainActor
protocol RecentFoodsProviding {
    func suggestions(context: ModelContext, limit: Int) -> [RecentFoodSuggestion]
}

/// Derives suggestions from active items and durable history snapshots.
/// This keeps suggestions local-first and offline with no extra storage.
@MainActor
struct LocalRecentFoods: RecentFoodsProviding {
    func suggestions(context: ModelContext, limit: Int) -> [RecentFoodSuggestion] {
        var byName: [String: (name: String, categoryID: String, lastUsedAt: Date, count: Int)] = [:]

        var itemDescriptor = FetchDescriptor<FoodItemRecord>(
            sortBy: [SortDescriptor(\.addedAt, order: .reverse)]
        )
        itemDescriptor.fetchLimit = 100
        for item in (try? context.fetch(itemDescriptor)) ?? [] {
            merge(byName: &byName, name: item.genericName, categoryID: item.normalizedCategoryID, usedAt: item.addedAt)
        }

        var historyDescriptor = FetchDescriptor<FoodHistoryEventRecord>(
            sortBy: [SortDescriptor(\.removedAt, order: .reverse)]
        )
        historyDescriptor.fetchLimit = 200
        for event in (try? context.fetch(historyDescriptor)) ?? [] {
            merge(byName: &byName, name: event.genericNameSnapshot, categoryID: event.normalizedCategoryIDSnapshot, usedAt: event.removedAt)
        }

        return byName.values
            .sorted { $0.lastUsedAt > $1.lastUsedAt }
            .prefix(limit)
            .map { RecentFoodSuggestion(
                id: UUID(),
                genericName: $0.name,
                categoryID: $0.categoryID,
                lastUsedAt: $0.lastUsedAt,
                useCount: $0.count
            ) }
    }

    private func merge(
        byName: inout [String: (name: String, categoryID: String, lastUsedAt: Date, count: Int)],
        name: String,
        categoryID: String,
        usedAt: Date
    ) {
        let cleaned = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return }
        let key = cleaned.lowercased()
        if var existing = byName[key] {
            existing.count += 1
            if usedAt > existing.lastUsedAt {
                existing.lastUsedAt = usedAt
                existing.categoryID = categoryID
                existing.name = cleaned
            }
            byName[key] = existing
        } else {
            byName[key] = (name: cleaned, categoryID: categoryID, lastUsedAt: usedAt, count: 1)
        }
    }
}