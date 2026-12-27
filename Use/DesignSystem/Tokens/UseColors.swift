//
//  UseColors.swift
//  Use
//
//  Created by Use project contributors on 04/08/2026.
//

import SwiftUI

/// Centralized color tokens. See `docs/DESIGN_SYSTEM.md` section 5.
/// Color is never the only state indicator.
enum UseColor {
    static let background = Color(hex: 0xFAFAF8)
    static let surface = Color(hex: 0xFFFFFF)
    static let textPrimary = Color(hex: 0x1A1A1A)
    static let textSecondary = Color(hex: 0x6B6B6B)
    static let ctaBlack = Color(hex: 0x111111)

    static let fresh = Color(hex: 0x4CAF50)
    static let useSoon = Color(hex: 0xFFB020)
    static let pastRecommendation = Color(hex: 0xFF4B4B)
    static let frozen = Color(hex: 0x4FC3F7)

    static let freshTint = Color(hex: 0x4CAF50, alpha: 0.12)
    static let useSoonTint = Color(hex: 0xFFB020, alpha: 0.12)
    static let pastRecommendationTint = Color(hex: 0xFF4B4B, alpha: 0.12)
    static let frozenTint = Color(hex: 0x4FC3F7, alpha: 0.12)

    // Glass tokens. `docs/DESIGN_SYSTEM.md` section 5.
    static let glass = Color.white.opacity(0.70)
    static let glassActive = Color(hex: 0x4CAF50, alpha: 0.12)

    /// Home status pill (cream/off-white with dark text). Section 3.
    static let statusPill = Color(hex: 0xF4EFE2)
    /// Trailing circle inside the black CTA pill.
    static let ctaTrailing = Color(hex: 0x2A2A2A)
}

extension Color {
    /// Creates a color from a 24-bit RGB value, e.g. `Color(hex: 0xFAFAF8)`.
    init(hex: UInt32, alpha: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: alpha
        )
    }
}
