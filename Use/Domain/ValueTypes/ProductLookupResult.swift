//
//  ProductLookupResult.swift
//  Use
//
//  Created by Use project contributors on 06/08/2026.
//

import Foundation

/// A resolved product for a barcode. Only the fields the app actually uses are
/// retained from any external response. See `docs/PRIVACY.md` section 3.
struct ProductLookupResult: Equatable, Sendable {
    enum Source: String, Equatable, Sendable {
        case cache
        case provider
        case user
    }

    let genericName: String
    let normalizedCategoryID: String
    let brand: String?
    let packageAmountText: String?
    let thumbnailURLString: String?
    let source: Source
}
