//
//  ZoneSelectorView.swift
//  Use
//
//  Created by Use project contributors on 05/08/2026.
//

import SwiftUI

/// Identifies a zone an item can move to or that can be selected. Unassigned
/// is a real target with no backing compartment.
enum StorageZoneTarget: Hashable {
    case unassigned
    case compartment(UUID)

    func name(in zones: [StorageZoneInfo]) -> String {
        zones.first { $0.target == self }?.name ?? "Unassigned"
    }

    /// Identifier used on menus and accessibility custom actions.
    var identifierSuffix: String {
        switch self {
        case .unassigned: "unassigned"
        case .compartment(let id): id.uuidString.lowercased()
        }
    }
}

/// Presentation model for one zone selector card.
struct StorageZoneInfo: Identifiable, Equatable {
    let target: StorageZoneTarget
    let name: String
    let systemImage: String
    let count: Int
    let urgentCount: Int

    var id: StorageZoneTarget { target }
}

/// PRD-MAP-001: horizontal rounded zone cards with an illustration, bold
/// label, item count, and an optional non-color urgent marker
/// (`docs/DESIGN_SYSTEM.md` section 10). Cards are also drop targets so an
/// item can be dragged onto the selector itself.
struct ZoneSelectorView: View {
    let zones: [StorageZoneInfo]
    @Binding var selected: StorageZoneTarget
    let onDropItem: (UUID, StorageZoneTarget) -> Bool
    var onRename: ((UUID) -> Void)?
    var onDelete: ((UUID) -> Void)?

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: UseSpacing.cardSpacing) {
                ForEach(zones) { zone in
                    Button {
                        withAnimation(.snappy(duration: 0.2)) {
                            selected = zone.target
                        }
                    } label: {
                        ZoneCard(
                            zone: zone,
                            isSelected: zone.target == selected,
                            isDropTarget: highlightedTarget == zone.target
                        )
                    }
                    .buttonStyle(.plain)
                    .dropDestination(for: ItemDragPayload.self) { payloads, _ in
                        guard let payload = payloads.first else { return false }
                        highlightedTarget = nil
                        return onDropItem(payload.itemID, zone.target)
                    } isTargeted: { isTargeted in
                        withAnimation(.snappy(duration: 0.15)) {
                            highlightedTarget = isTargeted ? zone.target : nil
                        }
                    }
                    .contextMenu {
                        if case .compartment(let id) = zone.target {
                            Button {
                                onRename?(id)
                            } label: {
                                Label("Rename", systemImage: "pencil")
                            }
                            Button(role: .destructive) {
                                onDelete?(id)
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                    }
                    .accessibilityIdentifier("zone-card-\(zoneNameIdentifier(zone.name))")
                    .accessibilityAddTraits(zone.target == selected ? [.isSelected] : [])
                }
            }
            .padding(.horizontal, UseSpacing.gutter)
            .padding(.vertical, UseSpacing.base)
        }
    }

    @State private var highlightedTarget: StorageZoneTarget?

    private func zoneNameIdentifier(_ name: String) -> String {
        name.lowercased().replacingOccurrences(of: " ", with: "-")
    }
}

private struct ZoneCard: View {
    let zone: StorageZoneInfo
    let isSelected: Bool
    let isDropTarget: Bool

    var body: some View {
        VStack(spacing: UseSpacing.base) {
            Image(systemName: zone.systemImage)
                .font(.system(size: 20, weight: .medium))
                .foregroundStyle(isSelected ? Color.white : UseColor.fresh)
                .frame(width: 40, height: 40)
                .background(
                    isSelected ? UseColor.fresh : UseColor.freshTint,
                    in: RoundedRectangle(cornerRadius: 12)
                )

            Text(zone.name)
                .font(UseTypography.bodyBold)
                .foregroundStyle(isSelected ? Color.white : UseColor.textPrimary)
                .lineLimit(1)

            HStack(spacing: 4) {
                Text("\(zone.count)")
                    .font(UseTypography.countdown)
                    .foregroundStyle(isSelected ? Color.white.opacity(0.85) : UseColor.textSecondary)
                if zone.urgentCount > 0 {
                    Label("\(zone.urgentCount)", systemImage: "exclamationmark.triangle.fill")
                        .font(UseTypography.countdown)
                        .foregroundStyle(UseColor.useSoon)
                        .accessibilityLabel("\(zone.urgentCount) need attention")
                }
            }
        }
        .padding(UseSpacing.cardSpacing)
        .frame(width: 128)
        .frame(minHeight: 100)
        .background(
            isSelected ? UseColor.ctaBlack : UseColor.surface,
            in: RoundedRectangle(cornerRadius: UseMetrics.cardRadius)
        )
        .overlay(
            RoundedRectangle(cornerRadius: UseMetrics.cardRadius)
                .stroke(
                    isDropTarget ? UseColor.fresh : (isSelected ? Color.clear : UseColor.textPrimary.opacity(0.08)),
                    lineWidth: isDropTarget ? 2 : 1
                )
        )
        .shadow(color: .black.opacity(0.05), radius: 4, x: 0, y: 2)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabel)
    }

    private var accessibilityLabel: String {
        var text = "\(zone.name), \(zone.count) items"
        if zone.urgentCount > 0 {
            text += ", \(zone.urgentCount) need attention"
        }
        if isSelected {
            text += ", selected"
        }
        return text
    }
}
