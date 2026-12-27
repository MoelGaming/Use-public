//
//  FreshnessBadge.swift
//  Use
//
//  Created by Use project contributors on 05/08/2026.
//

import SwiftUI

/// Non-color freshness indicator: icon and text always carry the meaning.
/// Color follows the design-system semantics. See `docs/DESIGN_SYSTEM.md`
/// section 8 (expiry badge) and section 5 (semantics).
struct FreshnessBadge: View {
    let projection: FreshnessProjection

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .bold))
            Text(projection.countdownText ?? projection.state.title)
                .font(UseTypography.countdown)
        }
        .foregroundStyle(color)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(tint, in: Capsule())
        .overlay(
            Capsule()
                .stroke(color.opacity(0.35), lineWidth: 1)
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    private var icon: String {
        switch projection.state {
        case .fresh: "checkmark.circle.fill"
        case .useSoon: "clock.fill"
        case .dueToday: "clock.badge.exclamationmark.fill"
        case .pastRecommendation: "exclamationmark.triangle.fill"
        case .requiresReview: "questionmark.circle.fill"
        }
    }

    private var color: Color {
        switch projection.state {
        case .fresh: UseColor.fresh
        case .useSoon, .dueToday: UseColor.useSoon
        case .pastRecommendation: UseColor.pastRecommendation
        case .requiresReview: UseColor.textSecondary
        }
    }

    private var tint: Color {
        switch projection.state {
        case .fresh: UseColor.freshTint
        case .useSoon, .dueToday: UseColor.useSoonTint
        case .pastRecommendation: UseColor.pastRecommendationTint
        case .requiresReview: UseColor.textSecondary.opacity(0.1)
        }
    }

    private var accessibilityText: String {
        var parts = [projection.state.title]
        if let countdownText = projection.countdownText, countdownText != projection.state.title {
            parts.append(countdownText)
        }
        parts.append("Source: \(projection.basis.title)")
        if projection.classification == .safety {
            parts.append("Safety-related printed date")
        } else if projection.classification == .quality {
            parts.append("Quality estimate")
        }
        if projection.isFrozenContext {
            parts.append("Frozen")
        }
        return parts.joined(separator: ". ")
    }
}

/// Blue frozen-context marker that can sit next to a freshness badge.
struct FrozenContextMark: View {
    var body: some View {
        Label("Frozen", systemImage: "snowflake")
            .font(UseTypography.countdown)
            .foregroundStyle(UseColor.frozen)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(UseColor.frozenTint, in: Capsule())
            .accessibilityLabel("Frozen context")
    }
}