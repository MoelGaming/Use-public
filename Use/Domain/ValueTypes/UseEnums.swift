//
//  UseEnums.swift
//  Use
//
//  Created by Use project contributors on 04/08/2026.
//

import Foundation

/// Persisted as a stable raw string. Never depend on enum ordinal position.
enum StorageKind: String, CaseIterable, Codable, Sendable {
    case fridge
    case freezer
}

/// Persisted as a stable raw string.
enum CompartmentKind: String, CaseIterable, Codable, Sendable {
    case shelf
    case drawer
    case doorShelf
    case freezerDrawer
    case custom
}

/// Persisted as a stable raw string.
enum PrintedDateKind: String, CaseIterable, Codable, Sendable {
    case useBy
    case bestBefore
    case unknown
}

/// Persisted as a stable raw string.
enum RecommendationBasis: String, CaseIterable, Codable, Sendable {
    case printedUseBy
    case printedBestBefore
    case openedEstimate
    case freezerQualityEstimate
    case manual
    case categoryEstimate
    case requiresReview
}

/// Persisted as a stable raw string.
enum RecommendationClassification: String, CaseIterable, Codable, Sendable {
    case safety
    case quality
    case unknown
}

/// Persisted as a stable raw string.
enum RecommendationConfidence: String, CaseIterable, Codable, Sendable {
    case high
    case medium
    case low
    case manual
}

/// Persisted as a stable raw string.
enum RemovalReason: String, CaseIterable, Codable, Sendable {
    case used
    case thrownAway
    case expired
    case donated
}

/// Persisted as a stable raw string. Unknown quantity is `nil`, never zero.
enum QuantityKind: String, CaseIterable, Codable, Sendable {
    case count
    case mass
    case volume
    case fraction
}
