//
//  ItemQuantity.swift
//  Use
//
//  Created by Use project contributors on 05/08/2026.
//

import Foundation

/// Optional quantity. Unknown quantity is `nil`, never zero.
/// See `docs/DATA_MODEL.md` section 6 and `docs/PRD_V1.md` section 11.
struct ItemQuantity: Equatable, Sendable {
    var kind: QuantityKind
    var value: Decimal
    var unit: String?

    /// Parses a quantity from user text. Zero and negative values are
    /// rejected so unknown (nil) stays distinct from zero.
    static func make(
        kind: QuantityKind,
        valueText: String,
        unit: String?,
        locale: Locale = .current
    ) throws -> ItemQuantity {
        let trimmed = valueText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard
            !trimmed.isEmpty,
            let value = Decimal(string: trimmed, locale: locale),
            value > 0
        else {
            throw UseError.invalidQuantity
        }
        let cleanedUnit = unit?.trimmingCharacters(in: .whitespacesAndNewlines)
        return ItemQuantity(
            kind: kind,
            value: value,
            unit: (cleanedUnit?.isEmpty ?? true) ? nil : cleanedUnit
        )
    }

    /// Deterministic display projection, e.g. "500 g" or "3".
    var displayText: String? {
        var text = DecimalFormatter.string(from: value)
        if let unit, !unit.isEmpty {
            text += " \(unit)"
        }
        return text
    }
}

/// Formats a `Decimal` without trailing zeros, e.g. `2.5` not `2.50`.
enum DecimalFormatter {
    static func string(from value: Decimal) -> String {
        let string = NSDecimalNumber(decimal: value).stringValue
        if string.contains(".") || string.contains(",") {
            return string
        }
        return string
    }
}