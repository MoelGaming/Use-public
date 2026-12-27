//
//  ScannedBarcode.swift
//  Use
//
//  Created by Use project contributors on 06/08/2026.
//

import Foundation

/// A single confirmed barcode observation from the scanner adapter.
/// See `docs/ARCHITECTURE.md` section 9.
struct ScannedBarcode: Equatable, Sendable {
    let payload: String
    let symbology: String
    let timestamp: Date
}
