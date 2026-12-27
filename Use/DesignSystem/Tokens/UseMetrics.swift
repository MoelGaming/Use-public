//
//  UseMetrics.swift
//  Use
//
//  Created by Use project contributors on 04/08/2026.
//

import Foundation

/// Centralized geometry tokens. See `docs/DESIGN_SYSTEM.md` section 2.
enum UseMetrics {
    static let minimumTarget: CGFloat = 44
    static let cardRadius: CGFloat = 16
    static let largeCardRadius: CGFloat = 20
    static let sheetRadius: CGFloat = 24

    /// Floating navigation capsule height. `docs/DESIGN_SYSTEM.md` section 4.
    static let tabBarHeight: CGFloat = 68
    /// Separate circular scan action size.
    static let scanButtonDiameter: CGFloat = 56
    /// Primary CTA pill height. `docs/DESIGN_SYSTEM.md` section 3.
    static let ctaHeight: CGFloat = 56
    /// How far the home content sheet overlaps the hero.
    static let sheetOverlap: CGFloat = 16
    /// Hero headline maximum lines before clamping.
    static let heroLineLimit = 2
}
