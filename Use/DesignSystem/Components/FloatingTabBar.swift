//
//  FloatingTabBar.swift
//  Use
//
//  Created by Use project contributors on 09/08/2026.
//

import SwiftUI

/// Floating Liquid Glass-style bottom navigation: four tabs in a frosted
/// capsule plus a separate circular scan action. `docs/DESIGN_SYSTEM.md`
/// section 4.
///
/// Accessibility:
/// - Every tab is a 44+ pt button with label, identifier, and selected trait.
/// - Reduce Motion removes the pill animation (simple state swap).
/// - Reduce Transparency swaps the material for an opaque white base.
struct FloatingTabBar: View {
    @Binding var selection: AppTab
    let onScan: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        HStack(spacing: UseSpacing.base) {
            // Normal widths keep four destinations visible. At narrow widths
            // or larger Dynamic Type sizes, preserve full labels and targets
            // rather than squeezing them below their intrinsic size.
            ViewThatFits(in: .horizontal) {
                tabs
                ScrollView(.horizontal) {
                    tabs.fixedSize(horizontal: true, vertical: false)
                }
                .scrollIndicators(.visible)
                .fixedSize(horizontal: false, vertical: true)
            }
            .padding(6)
            .background(barBackground)
            .clipShape(Capsule())
            .overlay {
                Capsule().stroke(Color.white.opacity(0.5), lineWidth: 1)
            }
            .shadow(color: Color.black.opacity(0.10), radius: 12, y: 5)
            .animation(reduceMotion ? nil : .snappy(duration: 0.20), value: selection)

            scanButton
        }
    }

    private var tabs: some View {
        HStack(spacing: 2) {
            tabButton(.home)
            tabButton(.storage)
            tabButton(.meals)
            tabButton(.insights)
        }
    }

    // MARK: Pieces

    @ViewBuilder
    private var barBackground: some View {
        if reduceTransparency {
            UseColor.surface
        } else {
            UseColor.glass
                .background(Material.ultraThin)
        }
    }

    private func tabButton(_ tab: AppTab) -> some View {
        let isActive = selection == tab
        return Button {
            selection = tab
        } label: {
            VStack(spacing: 2) {
                Image(systemName: tab.systemImage)
                    .font(.system(size: 24, weight: .semibold))
                    .symbolRenderingMode(.monochrome)
                Text(tab.title)
                    .font(.caption2.weight(.semibold))
                    .fixedSize(horizontal: true, vertical: false)
            }
            .foregroundStyle(isActive ? UseColor.textPrimary : UseColor.textSecondary)
            .padding(.horizontal, 2)
            .padding(.vertical, 4)
            .frame(minWidth: UseMetrics.minimumTarget, maxWidth: .infinity, minHeight: 52)
            .background(activeBackground(isActive), in: Capsule())
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .frame(minWidth: UseMetrics.minimumTarget, maxWidth: .infinity)
        .accessibilityLabel(tab.title)
        .accessibilityIdentifier("tab-\(tab.rawValue)")
        .accessibilityAddTraits(isActive ? [.isSelected] : [])
    }

    private func activeBackground(_ isActive: Bool) -> AnyShapeStyle {
        isActive ? AnyShapeStyle(UseColor.glassActive) : AnyShapeStyle(.clear)
    }

    private var scanButton: some View {
        Button(action: onScan) {
            ZStack {
                Circle()
                    .fill(UseColor.ctaBlack)
                Circle()
                    .strokeBorder(Color.white.opacity(0.35), lineWidth: 1)
                Image(systemName: "barcode.viewfinder")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(.white)
            }
            .frame(width: UseMetrics.scanButtonDiameter, height: UseMetrics.scanButtonDiameter)
        }
        .buttonStyle(.plain)
        .shadow(color: Color.black.opacity(0.10), radius: 8, y: 4)
        .accessibilityLabel("Scan a barcode")
        .accessibilityIdentifier("scan-fab")
    }
}

#Preview {
    VStack {
        Spacer()
        FloatingTabBar(selection: .constant(.home)) {}
    }
    .padding(UseSpacing.gutter)
    .background(UseColor.background)
}