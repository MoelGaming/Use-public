import Foundation

/// User-facing percentages converted losslessly to the repository fraction.
/// Unknown is an explicit choice, distinct from a known zero.
enum RemainingAmountInput {
    static func fraction(from text: String, decimalSeparator: String) -> Decimal? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: decimalSeparator, with: ".")
        let pieces = trimmed.split(separator: ".", omittingEmptySubsequences: false)
        guard (1...2).contains(pieces.count), pieces.allSatisfy({ part in
            !part.isEmpty && part.utf8.allSatisfy { (48...57).contains($0) }
        }), trimmed.count <= 38,
            let percent = Decimal(string: trimmed, locale: Locale(identifier: "en_US_POSIX")),
            !percent.isNaN, percent >= 0, percent <= 100 else { return nil }
        return percent / 100
    }

    static func percentText(for fraction: Decimal, decimalSeparator: String) -> String {
        NSDecimalNumber(decimal: fraction * 100).stringValue
            .replacingOccurrences(of: ".", with: decimalSeparator)
    }
}
