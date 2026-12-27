//
//  UseTypography.swift
//  Use
//
//  Created by Use project contributors on 04/08/2026.
//

import SwiftUI

/// Centralized typography roles. Roles are based on system text styles so text
/// scales with Dynamic Type. Decorative glyphs may still use fixed sizes.
/// See `docs/DESIGN_SYSTEM.md` sections 6 and 13.
enum UseTypography {
    /// Hero headline. Scales with Dynamic Type; clamp line count and scale at
    /// use sites so controls and meaning survive large sizes.
    static let hero = Font.system(.largeTitle, design: .rounded, weight: .heavy)
    static let heroSupporting = Font.system(.callout, design: .rounded, weight: .medium)
    static let sectionTitle = Font.system(.title2, design: .rounded, weight: .bold)
    static let body = Font.system(.subheadline, design: .rounded, weight: .regular)
    static let bodyBold = Font.system(.subheadline, design: .rounded, weight: .semibold)
    static let supporting = Font.system(.footnote, design: .rounded, weight: .regular)
    static let button = Font.system(.callout, design: .rounded, weight: .semibold)
    static let countdown = Font.system(.footnote, design: .rounded, weight: .bold).monospacedDigit()
}