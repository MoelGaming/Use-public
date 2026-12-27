//
//  ProductLookupService.swift
//  Use
//
//  Created by Use project contributors on 06/08/2026.
//

import Foundation

/// The typed result of resolving a barcode. Provider failure is NOT fatal:
/// the caller always keeps a manual path. See `docs/PRD_V1.md` PRD-BAR-002/003.
enum ProductLookupOutcome: Equatable {
    case found(ProductLookupResult)
    case notFound
    case providerUnavailable(String)
}

/// Read-only scan lookup boundary, injectable without a persistence store.
@MainActor
protocol ProductLookupResolving {
    func resolve(barcode: String) async -> ProductLookupOutcome
}

/// Composite lookup in PRD-BAR-002 order:
/// 1. Local corrected cache.
/// 2. Configured external provider (only when online lookup is enabled).
/// 3. Not found, which triggers manual generic classification.
struct ProductLookupService: ProductLookupResolving {
    private let cache: BarcodeCacheRepository
    private let provider: (any ProductLookupProvider)?
    private let onlineEnabled: () -> Bool

    init(
        cache: BarcodeCacheRepository,
        provider: (any ProductLookupProvider)?,
        onlineEnabled: @escaping () -> Bool
    ) {
        self.cache = cache
        self.provider = provider
        self.onlineEnabled = onlineEnabled
    }

    func resolve(barcode: String) async -> ProductLookupOutcome {
        if let cached = cache.lookup(barcode: barcode) {
            cache.recordUse(barcode: barcode)
            return .found(cached)
        }
        guard let provider, onlineEnabled() else {
            return .notFound
        }
        do {
            guard let result = try await provider.lookup(barcode: barcode) else {
                return .notFound
            }
            return .found(result)
        } catch {
            let message = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
            return .providerUnavailable(message)
        }
    }
}
