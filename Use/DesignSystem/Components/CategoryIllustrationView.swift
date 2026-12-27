//
//  CategoryIllustrationView.swift
//  Use
//
//  Created by Use project contributors on 05/08/2026.
//

import SwiftUI
import UIKit

/// Image fallback chain for item cards and zone visuals, per
/// `docs/DESIGN_SYSTEM.md` section 10: bundled category illustration, then
/// generic package illustration, then a text fallback. Missing images never
/// block identification. Bundled vector artwork replaces the symbol layers in
/// the design-polish milestone.
struct CategoryIllustrationView: View {
    let categoryID: String
    let itemName: String

    var body: some View {
        Group {
            if let symbol = Self.availableSymbol(FoodCatalog.category(for: categoryID).systemImage) {
                Image(systemName: symbol)
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(UseColor.fresh)
            } else if let symbol = Self.availableSymbol(UseIllustration.genericPackage) {
                Image(systemName: symbol)
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(UseColor.fresh)
            } else {
                Text(initials)
                    .font(UseTypography.sectionTitle)
                    .foregroundStyle(UseColor.fresh)
                    .accessibilityHidden(true)
            }
        }
        .frame(width: UseMetrics.minimumTarget, height: UseMetrics.minimumTarget)
        .background(UseColor.freshTint, in: RoundedRectangle(cornerRadius: 12))
        .accessibilityHidden(true)
    }

    /// Single initial from the item name; never empty because names are
    /// required and trimmed.
    private var initials: String {
        String(itemName.trimmingCharacters(in: .whitespacesAndNewlines).prefix(1)).uppercased()
    }

    /// Returns the symbol name only when the current system actually has it,
    /// so a missing symbol falls through instead of rendering empty.
    private static func availableSymbol(_ name: String) -> String? {
        UIImage(systemName: name) == nil ? nil : name
    }
}

/// Non-category visual fallbacks.
enum UseIllustration {
    /// Generic package used when the category has no illustration.
    static let genericPackage = "shippingbox.fill"
}
