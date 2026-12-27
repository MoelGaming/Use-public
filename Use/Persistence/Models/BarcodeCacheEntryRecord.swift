//
//  BarcodeCacheEntryRecord.swift
//  Use
//
//  Created by Use project contributors on 04/08/2026.
//

import Foundation
import SwiftData

/// Local barcode correction or lookup cache. User-corrected entries outrank
/// later remote responses. See `docs/DATA_MODEL.md` section 8.
/// Uniqueness is enforced by the repository's lookup-then-insert-update flow;
/// the `.unique` attribute is intentionally not used because SwiftData's store
/// traps during fetch when such a constraint coexists with several on-disk
/// containers in one process.
@Model
final class BarcodeCacheEntryRecord {
    var barcode: String
    var genericName: String
    var normalizedCategoryID: String
    var brand: String?
    var packageAmountText: String?
    var thumbnailURLString: String?
    var sourceRaw: String
    var isUserCorrected: Bool
    var createdAt: Date
    var lastUsedAt: Date
    var lastFetchedAt: Date?

    init(
        barcode: String,
        genericName: String,
        normalizedCategoryID: String = "unknown",
        brand: String? = nil,
        packageAmountText: String? = nil,
        thumbnailURLString: String? = nil,
        sourceRaw: String = "manual",
        isUserCorrected: Bool = false,
        createdAt: Date = Date(),
        lastUsedAt: Date = Date(),
        lastFetchedAt: Date? = nil
    ) {
        self.barcode = barcode
        self.genericName = genericName
        self.normalizedCategoryID = normalizedCategoryID
        self.brand = brand
        self.packageAmountText = packageAmountText
        self.thumbnailURLString = thumbnailURLString
        self.sourceRaw = sourceRaw
        self.isUserCorrected = isUserCorrected
        self.createdAt = createdAt
        self.lastUsedAt = lastUsedAt
        self.lastFetchedAt = lastFetchedAt
    }
}
