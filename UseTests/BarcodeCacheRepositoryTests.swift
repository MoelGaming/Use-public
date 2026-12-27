//
//  BarcodeCacheRepositoryTests.swift
//  UseTests
//
//  Created by Use project contributors on 06/08/2026.
//

import Foundation
import SwiftData
import Testing
@testable import Use

/// Local barcode cache behavior from `docs/DATA_MODEL.md` section 8:
/// uniqueness, user corrections outranking remote values, and cache clearing
/// never touching inventory (PRD-SET-001).
@MainActor
struct BarcodeCacheRepositoryTests {
    private func makeCache() throws -> (RepositoryHarness, BarcodeCacheRepository) {
        let harness = try RepositoryHarness()
        return (harness, BarcodeCacheRepository(context: harness.context, clock: FixedClock()))
    }

    @Test func upsertAndLookupRoundTrip() throws {
        let (_, cache) = try makeCache()
        let result = ProductLookupResult(
            genericName: "Yoghurt",
            normalizedCategoryID: "dairy",
            brand: "Arla",
            packageAmountText: "500g",
            thumbnailURLString: "https://example.invalid/thumb.jpg",
            source: .provider
        )
        cache.upsert(lookup: result, barcode: "123", lastFetchedAt: FixedClock().now())

        let read = cache.lookup(barcode: "123")
        #expect(read?.genericName == "Yoghurt")
        #expect(read?.normalizedCategoryID == "dairy")
        #expect(read?.brand == "Arla")
        #expect(read?.packageAmountText == "500g")
        #expect(read?.source == .cache)
    }

    @Test func barcodeStaysUnique() throws {
        let (harness, cache) = try makeCache()
        let result = ProductLookupResult(genericName: "A", normalizedCategoryID: "unknown", brand: nil, packageAmountText: nil, thumbnailURLString: nil, source: .provider)
        cache.upsert(lookup: result, barcode: "123", lastFetchedAt: nil)
        cache.upsert(lookup: result, barcode: "123", lastFetchedAt: nil)

        let entries = try harness.context.fetch(FetchDescriptor<BarcodeCacheEntryRecord>())
        #expect(entries.count == 1)
    }

    @Test func userCorrectionOverwritesProviderEntry() throws {
        let (_, cache) = try makeCache()
        let result = ProductLookupResult(genericName: "Remote", normalizedCategoryID: "meat", brand: nil, packageAmountText: nil, thumbnailURLString: nil, source: .provider)
        cache.upsert(lookup: result, barcode: "123", lastFetchedAt: nil)
        cache.upsertUserCorrection(barcode: "123", genericName: "My Local Name", categoryID: "dairy")

        let read = cache.lookup(barcode: "123")
        #expect(read?.genericName == "My Local Name")
        #expect(read?.normalizedCategoryID == "dairy")
    }

    @Test func providerNeverOverwritesUserCorrection() throws {
        let (_, cache) = try makeCache()
        cache.upsertUserCorrection(barcode: "123", genericName: "Correction", categoryID: "dairy")
        let result = ProductLookupResult(genericName: "Remote", normalizedCategoryID: "meat", brand: nil, packageAmountText: nil, thumbnailURLString: nil, source: .provider)
        cache.upsert(lookup: result, barcode: "123", lastFetchedAt: nil)

        let read = cache.lookup(barcode: "123")
        #expect(read?.genericName == "Correction")
        #expect(read?.normalizedCategoryID == "dairy")
    }

    @Test func clearRemovesCacheButKeepsInventory() throws {
        let (harness, cache) = try makeCache()
        cache.upsertUserCorrection(barcode: "123", genericName: "Correction", categoryID: "dairy")

        let unit = try harness.storage.createUnit(name: "Fridge", kind: .fridge)
        try harness.food.addItem(
            genericName: "Milk",
            categoryID: "dairy",
            brand: nil,
            storageUnit: unit,
            compartment: nil,
            quantity: nil,
            dateChoice: .reviewLater,
            barcode: "123",
            addedAt: FixedClock().now()
        )

        try cache.clear()

        #expect(cache.lookup(barcode: "123") == nil)
        #expect(harness.items.count == 1)
        #expect(harness.items.first?.barcode == "123")
    }
}