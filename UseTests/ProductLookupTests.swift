//
//  ProductLookupTests.swift
//  UseTests
//
//  Created by Use project contributors on 06/08/2026.
//

import Foundation
import Testing
@testable import Use

/// Lookup order (PRD-BAR-002) and failure behavior: cache first, then the
/// configured provider, then manual classification; provider failure is never
/// fatal and never corrupts local data.
@MainActor
struct ProductLookupTests {
    private func makeCache() throws -> (RepositoryHarness, BarcodeCacheRepository) {
        let harness = try RepositoryHarness()
        return (harness, BarcodeCacheRepository(context: harness.context, clock: FixedClock()))
    }

    private func service(
        _ cache: BarcodeCacheRepository,
        provider: (any ProductLookupProvider)?,
        online: Bool = true
    ) -> ProductLookupService {
        ProductLookupService(cache: cache, provider: provider, onlineEnabled: { online })
    }

    @Test func cacheHitWinsOverProvider() async throws {
        let (_, cache) = try makeCache()
        cache.upsertUserCorrection(barcode: "123", genericName: "Local Correction", categoryID: "dairy")
        let service = service(cache, provider: StubProductLookupProvider(name: "Remote", categoryID: "meat"))

        let outcome = await service.resolve(barcode: "123")
        guard case .found(let result) = outcome else {
            Issue.record("Expected a found result")
            return
        }
        #expect(result.genericName == "Local Correction")
        #expect(result.source == .cache)
    }

    @Test func providerResultIsReturnedWhenNoCache() async throws {
        let (_, cache) = try makeCache()
        let service = service(cache, provider: StubProductLookupProvider(name: "Remote Yoghurt", categoryID: "dairy"))

        let outcome = await service.resolve(barcode: "456")
        guard case .found(let result) = outcome else {
            Issue.record("Expected a found result")
            return
        }
        #expect(result.genericName == "Remote Yoghurt")
        #expect(result.source == .provider)
    }

    @Test func providerFailureNeverLooksFatal() async throws {
        let (_, cache) = try makeCache()
        let service = service(cache, provider: FailingProductLookupProvider())

        let outcome = await service.resolve(barcode: "789")
        guard case .providerUnavailable(let message) = outcome else {
            Issue.record("Expected providerUnavailable, got \(outcome)")
            return
        }
        #expect(!message.isEmpty)
    }

    @Test func unknownBarcodeReturnsNotFound() async throws {
        let (_, cache) = try makeCache()
        let service = service(cache, provider: nil)
        #expect(await service.resolve(barcode: "000") == .notFound)
    }

    @Test func onlineToggleOffSkipsProvider() async throws {
        let (_, cache) = try makeCache()
        let service = service(cache, provider: StubProductLookupProvider(name: "Remote", categoryID: "dairy"), online: false)
        #expect(await service.resolve(barcode: "456") == .notFound)
    }

    @Test func externalResultNeverMutatesCache() async throws {
        let (_, cache) = try makeCache()
        // The cache is only written by explicit callers, never by the service.
        let service = service(cache, provider: StubProductLookupProvider(name: "Remote", categoryID: "dairy"))
        _ = await service.resolve(barcode: "111")
        #expect(cache.lookup(barcode: "111") == nil)
    }
}