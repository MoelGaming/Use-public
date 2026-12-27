//
//  OpenFoodFactsProductLookupProvider.swift
//  Use
//
//  Created by Use project contributors on 06/08/2026.
//

import Foundation

/// Optional external product lookup via the Open Food Facts public API
/// (no key, no account). Only the barcode and request metadata leave the
/// device; only the fields the app uses are retained. See
/// `docs/PRIVACY.md` section 3.
struct OpenFoodFactsProductLookupProvider: ProductLookupProvider {
    private let session: URLSession
    private let baseURL: URL

    init(
        session: URLSession = Self.defaultSession(),
        baseURL: URL = URL(string: "https://world.openfoodfacts.org")!
    ) {
        self.session = session
        self.baseURL = baseURL
    }

    func lookup(barcode: String) async throws -> ProductLookupResult? {
        let url = baseURL
            .appendingPathComponent("api")
            .appendingPathComponent("v2")
            .appendingPathComponent("product")
            .appendingPathComponent(barcode + ".json")

        let (data, response) = try await session.data(from: url)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            let code = (response as? HTTPURLResponse)?.statusCode ?? -1
            throw ScanError.providerUnavailable("The service returned status \(code).")
        }

        let decoded: Response
        do {
            decoded = try JSONDecoder().decode(Response.self, from: data)
        } catch {
            throw ScanError.providerUnavailable("The response could not be read.")
        }

        guard decoded.status != 0, let product = decoded.product else {
            return nil
        }

        let name = Cleaned.optionalTrimmed(product.productName)
        guard let name else { return nil }

        return ProductLookupResult(
            genericName: name,
            normalizedCategoryID: Self.mapCategory(product.categories),
            brand: Cleaned.optionalTrimmed(product.brands),
            packageAmountText: Cleaned.optionalTrimmed(product.quantity),
            thumbnailURLString: product.imageFrontSmallURL,
            source: .provider
        )
    }

    // MARK: Category mapping

    /// Deterministic keyword mapping from the provider's free-text category
    /// list to the app's generic catalog. Unmapped products fall back to the
    /// "unknown" category so manual classification always remains available.
    private static func mapCategory(_ categories: String?) -> String {
        guard let lower = categories?.lowercased() else { return "unknown" }
        let keywords: [(needle: String, category: String)] = [
            ("dairy", "dairy"), ("cheese", "dairy"), ("yogurt", "dairy"), ("yoghurt", "dairy"), ("milk", "dairy"),
            ("beef", "meat"), ("pork", "meat"), ("chicken", "meat"), ("poultry", "meat"),
            ("meat", "meat"), ("sausage", "meat"), ("bacon", "meat"),
            ("fish", "fish"), ("seafood", "fish"), ("shrimp", "fish"),
            ("vegetable", "vegetables"), ("potato", "vegetables"), ("salad", "vegetables"),
            ("fruit", "fruit"), ("berry", "fruit"), ("banana", "fruit"),
            ("bread", "bread"), ("bakery", "bread"), ("biscuit", "bread"),
            ("egg", "eggs"),
            ("beverage", "drinks"), ("drink", "drinks"), ("juice", "drinks"), ("coffee", "drinks"), ("tea", "drinks"),
            ("frozen", "frozen"),
            ("snack", "snacks"), ("chocolate", "snacks"), ("confection", "snacks"), ("chip", "snacks"),
            ("sauce", "sauces"), ("condiment", "sauces"), ("spread", "sauces"), ("oil", "sauces"), ("vinegar", "sauces"),
            ("leftover", "leftovers"),
        ]
        for item in keywords where lower.contains(item.needle) {
            return item.category
        }
        return "unknown"
    }

    private static func defaultSession() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 10
        configuration.timeoutIntervalForResource = 15
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        return URLSession(configuration: configuration)
    }
}

/// Strict, intentionally narrow decode. Unrelated product-service fields are
/// not retained (PRIVACY §3, "Do not retain unnecessary product-service fields").
private struct Response: Decodable {
    let status: Int
    let product: Product?

    struct Product: Decodable {
        let productName: String?
        let categories: String?
        let brands: String?
        let quantity: String?
        let imageFrontSmallURL: String?

        enum CodingKeys: String, CodingKey {
            case productName = "product_name"
            case categories
            case brands
            case quantity
            case imageFrontSmallURL = "image_front_small_url"
        }
    }
}

private enum Cleaned {
    static func optionalTrimmed(_ value: String?) -> String? {
        guard let value else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}