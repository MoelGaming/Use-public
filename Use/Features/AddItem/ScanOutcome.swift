//
//  ScanOutcome.swift
//  Use
//
//  Created by Use project contributors on 06/08/2026.
//

import Foundation

/// The result of a completed scan flow, applied to the Add Item draft. No
/// persistent record exists yet. See `docs/ARCHITECTURE.md` section 9.
struct ScanOutcome: Equatable {
    let barcode: String
    let genericName: String
    let normalizedCategoryID: String
    let brand: String?
    let packageAmountText: String?
    let dateChoice: ItemDateChoice?
    let source: ProductLookupResult.Source
}
