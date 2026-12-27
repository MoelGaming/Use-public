//
//  FoodRepositoryShelfLifeTests.swift
//  UseTests
//
//  Created by Use project contributors on 05/08/2026.
//

import Foundation
import SwiftData
import Testing
@testable import Use

/// Opening, manual override, and ruleset recalculation behavior from
/// `docs/PRD_V1.md` sections 12 and 16 and `docs/DATA_MODEL.md` section 6.
@MainActor
struct FoodRepositoryShelfLifeTests {
    private func harnessWithRules(rules: [ShelfLifeRule]) throws -> (RepositoryHarness, ShelfLifeRuleset) {
        let harness = try RepositoryHarness()
        return (harness, ruleset(rules))
    }

    private func ruleset(_ rules: [ShelfLifeRule]) -> ShelfLifeRuleset {
        ShelfLifeRuleset(schemaVersion: 1, rulesetVersion: "test", generatedAt: "", rules: rules)
    }

    private func rule(
        id: String,
        category: String,
        kind: StorageKind,
        condition: ShelfLifeRuleCondition,
        days: Int,
        classification: RecommendationClassification = .quality
    ) -> ShelfLifeRule {
        ShelfLifeRule(
            id: id,
            categoryID: category,
            storageKind: kind,
            condition: condition,
            typicalDays: days,
            minimumDays: days,
            maximumDays: days,
            classification: classification,
            source: RuleSource(publisher: "Test", title: "Test", url: "test://", retrievedAt: "2026-08-05"),
            notes: nil
        )
    }

    private func makeFridgeItem(_ harness: RepositoryHarness, name: String = "Milk") throws -> (StorageUnitRecord, CompartmentRecord?, FoodItemRecord) {
        let fridge = try harness.storage.createUnit(name: "Fridge", kind: .fridge)
        let drawer = try harness.storage.createCompartment(name: "Drawer", kind: .drawer, in: fridge)
        let item = try harness.food.addItem(
            genericName: name,
            categoryID: "dairy",
            brand: nil,
            storageUnit: fridge,
            compartment: drawer,
            quantity: nil,
            dateChoice: .reviewLater,
            addedAt: Date(timeIntervalSince1970: 1_752_681_600)
        )
        return (fridge, drawer, item)
    }

    @Test func markOpenedPreservesPrintedDateAndRecalculates() throws {
        let (harness, rules) = try harnessWithRules(rules: [
            rule(id: "dairy-opened", category: "dairy", kind: .fridge, condition: .opened, days: 2),
        ])
        harness.food.applyRuleset(rules)

        let printed = Date(timeIntervalSince1970: 1_752_940_800)
        let (_, _, item) = try makeFridgeItem(harness)
        try harness.food.updateItem(
            item,
            genericName: "Milk",
            categoryID: "dairy",
            brand: nil,
            storageUnit: item.storageUnit!,
            compartment: item.compartment,
            quantity: nil,
            dateChoice: .manual(date: printed, kind: .useBy)
        )
        #expect(item.printedDate == printed)
        #expect(item.printedDateKind == .useBy)

        let openedAt = Date(timeIntervalSince1970: 1_752_681_600)
        try harness.food.markOpened(item, openedAt: openedAt)
        #expect(item.openedAt == openedAt)
        #expect(item.printedDate == printed)
        #expect(item.printedDateKind == .useBy)
        let expected = Calendar.current.date(byAdding: .day, value: 2, to: openedAt)!
        #expect(item.computedRecommendationDate == expected)
        #expect(item.recommendationBasis == .openedEstimate)
        #expect(item.recommendationClassification == .quality)
    }

    @Test func openedDateIsEditableAndRecalculates() throws {
        let (harness, rules) = try harnessWithRules(rules: [
            rule(id: "dairy-opened", category: "dairy", kind: .fridge, condition: .opened, days: 3),
        ])
        harness.food.applyRuleset(rules)
        let (_, _, item) = try makeFridgeItem(harness)

        let first = Date(timeIntervalSince1970: 1_752_681_600)
        try harness.food.markOpened(item, openedAt: first)
        let second = Date(timeIntervalSince1970: 1_752_768_000)
        try harness.food.updateOpenedDate(item, openedAt: second)

        #expect(item.openedAt == second)
        let expected = Calendar.current.date(byAdding: .day, value: 3, to: second)!
        #expect(item.computedRecommendationDate == expected)
    }

    @Test func clearOpenedRestoresPrintedDateBasedRecommendation() throws {
        let (harness, rules) = try harnessWithRules(rules: [
            rule(id: "dairy-opened", category: "dairy", kind: .fridge, condition: .opened, days: 3),
        ])
        harness.food.applyRuleset(rules)
        let printed = Date(timeIntervalSince1970: 1_753_027_200)
        let (_, _, item) = try makeFridgeItem(harness)
        try harness.food.updateItem(
            item,
            genericName: "Milk",
            categoryID: "dairy",
            brand: nil,
            storageUnit: item.storageUnit!,
            compartment: item.compartment,
            quantity: nil,
            dateChoice: .manual(date: printed, kind: .useBy)
        )
        try harness.food.markOpened(item, openedAt: Date(timeIntervalSince1970: 1_752_681_600))
        let openedEstimate = Calendar.current.date(byAdding: .day, value: 3, to: Date(timeIntervalSince1970: 1_752_681_600))!
        #expect(item.recommendationBasis == .openedEstimate)
        #expect(item.computedRecommendationDate == openedEstimate)

        try harness.food.clearOpened(item)
        #expect(item.openedAt == nil)
        #expect(item.recommendationBasis == .printedUseBy)
        #expect(item.computedRecommendationDate == printed)
        #expect(item.printedDate == printed)
    }

    @Test func manualRecommendationOverridesRulesAndSurvivesRecalculation() throws {
        let (harness, rules) = try harnessWithRules(rules: [
            rule(id: "dairy-stored", category: "dairy", kind: .fridge, condition: .stored, days: 30),
        ])
        harness.food.applyRuleset(rules)
        let (_, _, item) = try makeFridgeItem(harness)

        let manualDate = Date(timeIntervalSince1970: 1_752_768_000)
        try harness.food.setManualRecommendation(item, date: manualDate)
        #expect(item.manualRecommendationDate == manualDate)
        #expect(item.recommendationBasis == .manual)
        #expect(item.computedRecommendationDate == manualDate)

        harness.food.applyRuleset(ruleset([
            rule(id: "dairy-stored", category: "dairy", kind: .fridge, condition: .stored, days: 5),
        ]))
        let changed = try harness.food.recalculateEstimateDrivenItems()

        #expect(item.manualRecommendationDate == manualDate)
        #expect(item.computedRecommendationDate == manualDate)
        #expect(item.recommendationBasis == .manual)
        #expect(changed == false)
    }

    @Test func recalculateEstimateDrivenItemsAppliesRuleChangeToEstimateItems() throws {
        let (harness, rules) = try harnessWithRules(rules: [
            rule(id: "dairy-stored", category: "dairy", kind: .fridge, condition: .stored, days: 30),
        ])
        harness.food.applyRuleset(rules)
        let (_, _, item) = try makeFridgeItem(harness)
        #expect(item.recommendationBasis == .categoryEstimate)

        harness.food.applyRuleset(ruleset([
            rule(id: "dairy-stored", category: "dairy", kind: .fridge, condition: .stored, days: 5),
        ]))
        let changed = try harness.food.recalculateEstimateDrivenItems()
        #expect(changed)
        let expected = Calendar.current.date(byAdding: .day, value: 5, to: item.addedAt)!
        #expect(item.computedRecommendationDate == expected)
    }

    @Test func recalculateNeverTouchesPrintedDate() throws {
        let (harness, rules) = try harnessWithRules(rules: [
            rule(id: "dairy-opened", category: "dairy", kind: .fridge, condition: .opened, days: 3),
        ])
        harness.food.applyRuleset(rules)
        let printed = Date(timeIntervalSince1970: 1_752_940_800)
        let (_, _, item) = try makeFridgeItem(harness)
        try harness.food.updateItem(
            item,
            genericName: "Milk",
            categoryID: "dairy",
            brand: nil,
            storageUnit: item.storageUnit!,
            compartment: item.compartment,
            quantity: nil,
            dateChoice: .manual(date: printed, kind: .useBy)
        )
        try harness.food.markOpened(item, openedAt: Date(timeIntervalSince1970: 1_752_681_600))

        harness.food.applyRuleset(ruleset([]))
        _ = try harness.food.recalculateEstimateDrivenItems()

        #expect(item.printedDate == printed)
        #expect(item.printedDateKind == .useBy)
    }

    @Test func freezerRecommendationUsesFrozenDateQualityEstimate() throws {
        let (harness, rules) = try harnessWithRules(rules: [
            rule(id: "dairy-frozen", category: "dairy", kind: .freezer, condition: .frozen, days: 90),
        ])
        harness.food.applyRuleset(rules)
        let freezer = try harness.storage.createUnit(name: "Freezer", kind: .freezer)
        let frozenAt = Date(timeIntervalSince1970: 1_752_681_600)
        let item = try harness.food.addItem(
            genericName: "Cheese",
            categoryID: "dairy",
            brand: nil,
            storageUnit: freezer,
            compartment: nil,
            quantity: nil,
            dateChoice: .reviewLater,
            frozenAt: frozenAt,
            addedAt: frozenAt
        )
        #expect(item.recommendationBasis == .freezerQualityEstimate)
        #expect(item.recommendationClassification == .quality)
        let expected = Calendar.current.date(byAdding: .day, value: 90, to: frozenAt)!
        #expect(item.computedRecommendationDate == expected)
    }

    @Test func removalSnapshotIncludesOpenedAndManualDates() throws {
        let (harness, rules) = try harnessWithRules(rules: [
            rule(id: "dairy-opened", category: "dairy", kind: .fridge, condition: .opened, days: 3),
        ])
        harness.food.applyRuleset(rules)
        let (_, _, item) = try makeFridgeItem(harness)
        let openedAt = Date(timeIntervalSince1970: 1_752_681_600)
        try harness.food.markOpened(item, openedAt: openedAt)

        _ = try harness.food.removeItem(item, reason: .used)
        #expect(harness.items.isEmpty)
        #expect(harness.history.count == 1)
        let event = harness.history.first!
        #expect(event.openedAtSnapshot == openedAt)
        #expect(event.manualRecommendationDateSnapshot == nil)
        #expect(event.recommendationBasis == .openedEstimate)

        let restored = try harness.food.undoRemoval(undoToken: try #require(event.undoToken))
        #expect(restored)
        let itemAfter = try harness.context.fetch(FetchDescriptor<FoodItemRecord>()).first!
        #expect(itemAfter.openedAt == openedAt)
        #expect(itemAfter.recommendationBasis == .openedEstimate)
    }
}