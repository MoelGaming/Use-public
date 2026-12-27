//
//  ZoneItemCard.swift
//  Use
//
//  Created by Use project contributors on 05/08/2026.
//

import Foundation
import SwiftUI

/// A single item in the visual grid, approximately 4:5
/// (`docs/DESIGN_SYSTEM.md` section 10): illustration on top, name and expiry
/// badge in a semi-transparent strip, plus a count badge when identical items
/// share the zone. Exposes accessible Move actions so VoiceOver can move
/// without dragging (PRD-MAP-004).
struct ZoneItemCard: View {
    let item: FoodItemRecord
    let groupedCount: Int
    let zones: [StorageZoneInfo]
    let onMove: (FoodItemRecord, StorageZoneTarget) -> Void

    var body: some View {
        VStack(spacing: 0) {
            CategoryIllustrationView(categoryID: item.normalizedCategoryID, itemName: item.genericName)
                .frame(maxWidth: .infinity, minHeight: 68)
                .background(UseColor.freshTint.opacity(0.35))
                .clipShape(UnevenRoundedRectangle(topLeadingRadius: UseMetrics.cardRadius, bottomLeadingRadius: 0, bottomTrailingRadius: 0, topTrailingRadius: UseMetrics.cardRadius))

            VStack(alignment: .leading, spacing: 5) {
                Text(item.genericName)
                    .font(UseTypography.bodyBold)
                    .foregroundStyle(UseColor.textPrimary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                HStack(spacing: 6) {
                    DateBadge(item: item)
                    if groupedCount > 1 {
                        Text("×\(groupedCount)")
                            .font(UseTypography.countdown)
                            .foregroundStyle(UseColor.textSecondary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(UseColor.background, in: Capsule())
                            .accessibilityLabel("\(groupedCount) grouped")
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(10)
        }
        .background(UseColor.surface)
        .clipShape(RoundedRectangle(cornerRadius: UseMetrics.cardRadius))
        .overlay(
            RoundedRectangle(cornerRadius: UseMetrics.cardRadius)
                .stroke(UseColor.textPrimary.opacity(0.06), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.04), radius: 4, x: 0, y: 2)
        .contentShape(RoundedRectangle(cornerRadius: UseMetrics.cardRadius))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(item.genericName), \(DateLabel.text(for: item))")
        .accessibilityHint("Swipe up or down for actions")
        .accessibilityActions {
            ForEach(zones) { zone in
                Button("Move to \(zone.name)") {
                    onMove(item, zone.target)
                }
            }
        }
        .contextMenu {
            ForEach(zones) { zone in
                Button {
                    onMove(item, zone.target)
                } label: {
                    Label("Move to \(zone.name)", systemImage: "arrow.right.circle")
                }
            }
        }
    }
}

/// Non-color one-line date status used on compact cards.
enum DateLabel {
    static func text(for item: FoodItemRecord) -> String {
        if item.needsReview {
            return "Needs review"
        }
        guard let date = item.computedRecommendationDate else {
            return "No date confirmed"
        }
        return "\(item.recommendationBasis.label), \(date.formatted(.dateTime.day().month().year()))"
    }
}