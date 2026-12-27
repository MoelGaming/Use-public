//
//  ZoneItemGrid.swift
//  Use
//
//  Created by Use project contributors on 05/08/2026.
//

import SwiftData
import SwiftUI

/// Responsive two- or three-column item grid for one zone
/// (`docs/DESIGN_SYSTEM.md` section 12). Cards are draggable; the grid is a
/// drop target for its own zone; failed drops reject the drag so the original
/// location is restored.
struct ZoneItemGrid: View {
    let items: [FoodItemRecord]
    let zones: [StorageZoneInfo]
    let target: StorageZoneTarget
    let onDropItem: (UUID, StorageZoneTarget) -> Bool

    var body: some View {
        ScrollView {
            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: 104, maximum: 150), spacing: UseSpacing.cardSpacing)],
                spacing: UseSpacing.cardSpacing
            ) {
                ForEach(items) { item in
                    NavigationLink(value: item) {
                        ZoneItemCard(
                            item: item,
                            groupedCount: groupedCount(for: item),
                            zones: zones,
                            onMove: { movedItem, target in
                                _ = onDropItem(movedItem.id, target)
                            }
                        )
                        .draggable(ItemDragPayload(itemID: item.id))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, UseSpacing.gutter)
            .padding(.top, UseSpacing.base)
            .padding(.bottom, UseSpacing.gutter)
        }
        .dropDestination(for: ItemDragPayload.self) { payloads, _ in
            guard let payload = payloads.first else { return false }
            isDropTargeted = false
            return onDropItem(payload.itemID, target)
        } isTargeted: { isTargeted in
            withAnimation(.snappy(duration: 0.15)) {
                isDropTargeted = isTargeted
            }
        }
        .overlay(alignment: .top) {
            if isDropTargeted {
                RoundedRectangle(cornerRadius: UseMetrics.cardRadius)
                    .stroke(UseColor.fresh, style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
                    .padding(UseSpacing.base)
                    .allowsHitTesting(false)
            }
        }
    }

    @State private var isDropTargeted = false

    private func groupedCount(for item: FoodItemRecord) -> Int {
        items.filter { $0.genericName == item.genericName && $0.normalizedCategoryID == item.normalizedCategoryID }.count
    }
}

/// List-view alternative (PRD-MAP-004): same data in rows, each with a Move
/// button so movement never depends on drag.
struct ZoneItemList: View {
    let items: [FoodItemRecord]
    let zones: [StorageZoneInfo]
    let target: StorageZoneTarget
    let onDropItem: (UUID, StorageZoneTarget) -> Bool
    let onMoveRequest: (FoodItemRecord) -> Void

    var body: some View {
        List {
            ForEach(items) { item in
                HStack(spacing: 0) {
                    NavigationLink(value: item) {
                        ItemListRow(item: item)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    Button {
                        onMoveRequest(item)
                    } label: {
                        Image(systemName: "arrow.left.and.right.circle")
                            .font(.system(size: 20))
                            .foregroundStyle(UseColor.fresh)
                    }
                    .buttonStyle(.borderless)
                    .frame(width: UseMetrics.minimumTarget, height: UseMetrics.minimumTarget)
                    .accessibilityLabel("Move \(item.genericName)")
                    .accessibilityIdentifier("move-item-button")
                }
                .listRowInsets(EdgeInsets(top: 4, leading: UseSpacing.gutter, bottom: 4, trailing: UseSpacing.base))
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .dropDestination(for: ItemDragPayload.self) { payloads, _ in
            guard let payload = payloads.first else { return false }
            isDropTargeted = false
            return onDropItem(payload.itemID, target)
        } isTargeted: { isTargeted in
            withAnimation(.snappy(duration: 0.15)) {
                isDropTargeted = isTargeted
            }
        }
        .overlay(alignment: .top) {
            if isDropTargeted {
                RoundedRectangle(cornerRadius: UseMetrics.cardRadius)
                    .stroke(UseColor.fresh, style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
                    .padding(UseSpacing.base)
                    .allowsHitTesting(false)
            }
        }
    }

    @State private var isDropTargeted = false
}

/// Shared empty state for a zone without items.
struct ZoneEmptyState: View {
    let zoneName: String

    var body: some View {
        ContentUnavailableView {
            Label("Nothing here yet", systemImage: "tray")
        } description: {
            Text("Add an item, or move one here by dragging or using Move.")
        }
        .accessibilityLabel("\(zoneName) is empty")
    }
}