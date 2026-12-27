//
//  OpenFoodFactsProductLookupProviderTests.swift
//  UseTests
//
//  Created by Use project contributors on 06/08/2026.
//

import Foundation
import Testing
@testable import Use

/// OpenFacts adapter decoding against stubbed HTTP responses. No network is
/// touched: a `URLProtocol` stub replays canned payloads (TEST_PLAN 5.1.2).
@MainActor
struct OpenFoodFactsProductLookupProviderTests {
    private func provider(responder: @escaping @Sendable (URLRequest) throws -> (Data, HTTPURLResponse)) -> OpenFoodFactsProductLookupProvider {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubURLProtocol.self]
        let session = URLSession(configuration: configuration)
        StubURLProtocol.handler = responder
        return OpenFoodFactsProductLookupProvider(session: session)
    }

    /// Tests share one `StubURLProtocol.handler`, so they run serially.
    @Test(.serialized) func foundProductMapsToResult() async throws {
        let sut = provider { request in
            let data = """
            {
              "status": 1,
              "product": {
                "product_name": "  Yoghurt Natural  ",
                "categories": "Dairy, Yoghurts",
                "brands": " Arla ",
                "quantity": "500 g",
                "image_front_small_url": "https://example.com/thumb.jpg"
              }
            }
            """.data(using: .utf8)!
            return (data, HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!)
        }

        let result = try await sut.lookup(barcode: "5701234567890")
        #expect(result?.genericName == "Yoghurt Natural")
        #expect(result?.normalizedCategoryID == "dairy")
        #expect(result?.brand == "Arla")
        #expect(result?.packageAmountText == "500 g")
        #expect(result?.thumbnailURLString == "https://example.com/thumb.jpg")
        #expect(result?.source == .provider)
    }

    @Test(.serialized) func notFoundStatusReturnsNil() async throws {
        let sut = provider { request in
            let data = #"{ "status": 0, "product": null }"#.data(using: .utf8)!
            return (data, HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!)
        }
        #expect(try await sut.lookup(barcode: "99999999999") == nil)
    }

    @Test(.serialized) func httpErrorThrowsProviderUnavailable() async throws {
        let sut = provider { request in
            (Data(), HTTPURLResponse(url: request.url!, statusCode: 500, httpVersion: nil, headerFields: nil)!)
        }
        await #expect(throws: ScanError.self) {
            _ = try await sut.lookup(barcode: "5701234567890")
        }
    }

    @Test(.serialized) func unmappedCategoryFallsBackToUnknown() async throws {
        let sut = provider { request in
            let data = #"{ "status": 1, "product": { "product_name": "Gadget Kit" } }"#.data(using: .utf8)!
            return (data, HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!)
        }
        let result = try await sut.lookup(barcode: "5700000000000")
        #expect(result?.normalizedCategoryID == "unknown")
        #expect(result?.brand == nil)
    }
}

/// Minimal URLProtocol stub kept test-local so no app code learns about it.
/// The whole type is nonisolated: URLSession invokes it off the main actor.
private nonisolated final class StubURLProtocol: URLProtocol, @unchecked Sendable {
    nonisolated(unsafe) static var handler: (@Sendable (URLRequest) throws -> (Data, HTTPURLResponse))?

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let handler = Self.handler else {
            client?.urlProtocol(self, didFailWithError: URLError(.unsupportedURL))
            return
        }
        do {
            let (data, response) = try handler(request)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}
}