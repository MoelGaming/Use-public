//
//  GoingBadView.swift
//  Use
//
//  Created by Use project contributors on 05/08/2026.
//

import SwiftData
import SwiftUI

/// Deterministic urgency list with filters. PRD-GOB-001..004: every row shows
/// name, relevant date, date source, location, and quick actions; the UI keeps
/// safety dates distinct from quality estimates.
struct GoingBadView: View {
    @Environment(\.appEnvironment) private var environment
    @Environment(AppRouter.self) private var router

    @Query private var items: [FoodItemRecord]
    @State private var filter: GoingBadFilter = .all

    var body: some View {
        List {
            Section {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: UseSpacing.base) {
                        ForEach(GoingBadFilter.allCases) { option in
                            Button {
                                filter = option
                            } label: {
                                Text(option.title)
                                    .font(UseTypography.body)
                                    .padding(.horizontal, UseSpacing.gutter)
                                    .padding(.vertical, UseSpacing.base)
                                    .background(option == filter ? UseColor.ctaBlack : UseColor.surface, in: Capsule())
                                    .foregroundStyle(option == filter ? Color.white : UseColor.textPrimary)
                            }
                            .frame(minHeight: UseMetrics.minimumTarget)
                        }
                    }
                }
                .listRowInsets(EdgeInsets())
            }

            if rows.isEmpty {
                Section {
                    ContentUnavailableView {
                        Label("Nothing here", systemImage: "checkmark.circle")
                    } description: {
                        Text("No tracked items match this filter.")
                    }
                }
            } else {
                Section {
                    ForEach(rows) { row in
                        GoingBadRowView(row: row, item: item(for: row))
                    }
                }
            }
        }
        .navigationTitle("Going Bad")
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("going-bad-list")
    }

    private func item(for row: GoingBadRow) -> FoodItemRecord? {
        items.first { $0.id == row.itemID }
    }

    private var renderedRows: [GoingBadRow] {
        let now = environment?.clock.now() ?? Date()
        let calendar = Calendar.current
        return items.map { item in
            GoingBadRow(
                itemID: item.id,
                name: item.genericName,
                projection: FreshnessProjector.project(item.storedRecommendation, now: now, calendar: calendar),
                unitName: item.storageUnit?.name ?? "Unassigned",
                compartmentName: item.compartment?.name
            )
        }
    }

    private var rows: [GoingBadRow] {
        let sortedRows = GoingBadSorter.sorted(renderedRows)
        return GoingBadSorter.filtered(sortedRows, filter: filter)
    }
}

private struct GoingBadRowView: View {
    @Environment(AppRouter.self) private var router

    let row: GoingBadRow
    let item: FoodItemRecord?

    @State private var isPresentingOpenedSheet = false

    var body: some View {
        NavigationLink(value: row.itemID) {
            HStack(spacing: UseSpacing.cardSpacing) {
                Image(systemName: FoodCatalog.category(for: item?.normalizedCategoryID ?? "unknown").systemImage)
                    .font(.system(size: 18))
                    .foregroundStyle(UseColor.fresh)
                    .frame(width: 36, height: 36)
                    .background(UseColor.freshTint, in: RoundedRectangle(cornerRadius: 12))

                VStack(alignment: .leading, spacing: 2) {
                    Text(row.name)
                        .font(UseTypography.bodyBold)
                        .foregroundStyle(UseColor.textPrimary)
                    Text(subtitle)
                        .font(UseTypography.supporting)
                        .foregroundStyle(UseColor.textSecondary)
                        .lineLimit(2)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 6) {
                    HStack(spacing: 6) {
                        FreshnessBadge(projection: row.projection)
                        if row.projection.isFrozenContext {
                            FrozenContextMark()
                        }
                    }
                    if canOpen {
                        Button {
                            isPresentingOpenedSheet = true
                        } label: {
                            Label("Mark as opened", systemImage: "clock")
                                .font(UseTypography.supporting)
                        }
                        .buttonStyle(.borderless)
                        .frame(minHeight: UseMetrics.minimumTarget)
                        .accessibilityLabel("Mark \(row.name) as opened")
                    }
                }
            }
            .contentShape(Rectangle())
        }
        .contextMenu {
            Button("Mark as used") {
                router.present(.removalReason(row.itemID))
            }
            if canOpen {
                Button("Mark as opened") {
                    isPresentingOpenedSheet = true
                }
            }
        }
        .blocksQuickRoutes(isPresentingOpenedSheet)
        .sheet(isPresented: $isPresentingOpenedSheet) {
            if let item {
                OpenedDateSheet(item: item)
            }
        }
    }

    private var canOpen: Bool {
        guard let item, item.openedAt == nil else { return false }
        return item.storageUnit?.kind == .fridge
    }

    private var subtitle: String {
        var parts = [row.projection.basis.title]
        if let date = row.projection.recommendationDate {
            parts.append(GoingBadRowView.formatter.string(from: date))
        }
        parts.append(row.unitName)
        if let compartmentName = row.compartmentName {
            parts.append(compartmentName)
        }
        return parts.joined(separator: " · ")
    }

    static let formatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter
    }()
}