//
//  BarcodeCacheRepository.swift
//  Use
//
//  Created by Use project contributors on 06/08/2026.
//

import Foundation
import os
import SwiftData

/// Owns the local barcode cache. User-corrected entries outrank later remote
/// responses and are never overwritten by provider results unless the user
/// corrects again. Clearing the cache never touches inventory.
/// See `docs/DATA_MODEL.md` section 8 and `docs/PRIVACY.md` section 8.
@MainActor
final class BarcodeCacheRepository {
    private let context: ModelContext
    private let clock: any AppClock

    init(context: ModelContext, clock: any AppClock) {
        self.context = context
        self.clock = clock
    }

    /// Reads a cached product. Corrections and prior lookups both resolve here.
    func lookup(barcode: String) -> ProductLookupResult? {
        guard let entry = fetch(barcode) else { return nil }
        return ProductLookupResult(
            genericName: entry.genericName,
            normalizedCategoryID: entry.normalizedCategoryID,
            brand: entry.brand,
            packageAmountText: entry.packageAmountText,
            thumbnailURLString: entry.thumbnailURLString,
            source: .cache
        )
    }

    /// Refreshes the recency marker used by cache management.
    func recordUse(barcode: String) {
        guard let entry = fetch(barcode) else { return }
        entry.lastUsedAt = clock.now()
        saveSafely()
    }

    /// Stores a provider or cache-backed resolution. Never overwrites a
    /// user-corrected entry (DATA_MODEL §8).
    func upsert(lookup result: ProductLookupResult, barcode: String, lastFetchedAt: Date?) {
        if let entry = fetch(barcode), entry.isUserCorrected {
            return
        }
        let entry = entry(for: barcode)
        entry.genericName = result.genericName
        entry.normalizedCategoryID = result.normalizedCategoryID
        entry.brand = result.brand
        entry.packageAmountText = result.packageAmountText
        entry.thumbnailURLString = result.thumbnailURLString
        entry.sourceRaw = "provider"
        entry.isUserCorrected = false
        entry.lastFetchedAt = lastFetchedAt
        entry.lastUsedAt = clock.now()
        saveSafely()
    }

    /// Stores the user's explicit classification. Overwrites any previous
    /// entry for the barcode (PRD-BAR-004).
    func upsertUserCorrection(
        barcode: String,
        genericName: String,
        categoryID: String = "unknown",
        brand: String? = nil,
        packageAmountText: String? = nil
    ) {
        let entry = entry(for: barcode)
        entry.genericName = genericName
        entry.normalizedCategoryID = categoryID
        entry.brand = brand
        entry.packageAmountText = packageAmountText
        entry.thumbnailURLString = nil
        entry.sourceRaw = "user"
        entry.isUserCorrected = true
        entry.lastUsedAt = clock.now()
        saveSafely()
    }

    /// PRD-SET-001: clears barcode cache entries without touching inventory.
    func clear() throws {
        let entries = try context.fetch(FetchDescriptor<BarcodeCacheEntryRecord>())
        for entry in entries {
            context.delete(entry)
        }
        do {
            try context.save()
        } catch {
            context.rollback()
            throw UseError.persistence(error.localizedDescription)
        }
    }

    // MARK: Helpers

    private func fetch(_ barcode: String) -> BarcodeCacheEntryRecord? {
        // Manual scan instead of #Predicate: string captures in #Predicate
        // trap on this toolchain (UUID predicates elsewhere work). The cache
        // is bounded, so a full fetch is cheap.
        let all = (try? context.fetch(FetchDescriptor<BarcodeCacheEntryRecord>())) ?? []
        return all.first { $0.barcode == barcode }
    }

    private func entry(for barcode: String) -> BarcodeCacheEntryRecord {
        if let existing = fetch(barcode) {
            return existing
        }
        let entry = BarcodeCacheEntryRecord(
            barcode: barcode,
            genericName: "",
            createdAt: clock.now(),
            lastUsedAt: clock.now()
        )
        context.insert(entry)
        return entry
    }

    private func saveSafely() {
        do {
            try context.save()
        } catch {
            context.rollback()
            Logger.scanning.error("Could not save barcode cache entry: \(error.localizedDescription, privacy: .public)")
        }
    }
}
