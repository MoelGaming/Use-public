//
//  ProductLookupProvider.swift
//  Use
//
//  Created by Use project contributors on 06/08/2026.
//

import Foundation

/// Replaceable product lookup. The remote DTO is isolated inside each provider
/// and only the payload the app retains is mapped out. See
/// `docs/ARCHITECTURE.md` section 10.
protocol ProductLookupProvider: Sendable {
    /// Returns nil when the barcode is genuinely unknown to this provider.
    func lookup(barcode: String) async throws -> ProductLookupResult?
}

/// A deterministic provider for previews and mock-mode UI tests. Never touches
/// the network.
struct StubProductLookupProvider: ProductLookupProvider {
    let name: String
    let categoryID: String
    let brand: String?

    init(name: String, categoryID: String = "unknown", brand: String? = nil) {
        self.name = name
        self.categoryID = categoryID
        self.brand = brand
    }

    func lookup(barcode: String) async throws -> ProductLookupResult? {
        ProductLookupResult(
            genericName: name,
            normalizedCategoryID: categoryID,
            brand: brand,
            packageAmountText: nil,
            thumbnailURLString: nil,
            source: .provider
        )
    }
}

/// A provider that always fails, used to exercise the offline fallback.
struct FailingProductLookupProvider: ProductLookupProvider {
    struct Unavailable: LocalizedError {
        var errorDescription: String? { "The service is unreachable." }
    }

    func lookup(barcode: String) async throws -> ProductLookupResult? {
        throw Unavailable()
    }
}