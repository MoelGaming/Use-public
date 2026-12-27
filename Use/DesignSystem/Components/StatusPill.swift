//
//  StatusPill.swift
//  Use
//
//  Created by Use project contributors on 09/08/2026.
//

import SwiftUI

/// Concise home status pill: cream/off-white capsule with dark text carrying
/// state, so color alone never communicates meaning. `docs/DESIGN_SYSTEM.md`
/// section 3.
struct StatusPill: View {
    let title: String
    var systemImage: String? = nil

    var body: some View {
        HStack(spacing: 6) {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(UseTypography.supporting)
            }
            Text(title)
                .font(UseTypography.supporting)
                .fontWeight(.semibold)
        }
        .foregroundStyle(UseColor.textPrimary)
        .padding(.horizontal, UseSpacing.cardSpacing)
        .padding(.vertical, 6)
        .background(UseColor.statusPill, in: Capsule())
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    StatusPill(title: "3 need attention", systemImage: "exclamationmark.triangle.fill")
}