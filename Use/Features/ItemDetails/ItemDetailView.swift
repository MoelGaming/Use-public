//
//  ItemDetailView.swift
//  Use
//
//  Created by Use project contributors on 05/08/2026.
//

import SwiftData
import SwiftUI

/// Item detail with edit and removal entry points. Reads through a query so
/// the view reacts safely when the item is removed.
struct ItemDetailView: View {
    let itemID: UUID

    @Environment(AppRouter.self) private var router
    @Environment(\.dismiss) private var dismiss
    @Environment(\.appEnvironment) private var environment

    @Query private var items: [FoodItemRecord]

    @State private var isPresentingEditor = false
    @State private var isPresentingOpenedSheet = false
    @State private var isPresentingRemaining = false

    init(itemID: UUID) {
        self.itemID = itemID
        let targetID = itemID
        _items = Query(filter: #Predicate<FoodItemRecord> { $0.id == targetID })
    }

    var body: some View {
        Group {
            if let item = items.first {
                content(for: item)
            } else {
                ContentUnavailableView {
                    Label("Item removed", systemImage: "checkmark.circle")
                } description: {
                    Text("This item was removed from your inventory.")
                }
                .onAppear {
                    dismiss()
                }
            }
        }
        .navigationTitle("Item")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func content(for item: FoodItemRecord) -> some View {
        List {
            Section {
                HStack(spacing: UseSpacing.cardSpacing) {
                    Image(systemName: FoodCatalog.category(for: item.normalizedCategoryID).systemImage)
                        .font(.system(size: 20))
                        .foregroundStyle(UseColor.fresh)
                        .frame(width: 40, height: 40)
                        .background(UseColor.freshTint, in: RoundedRectangle(cornerRadius: 12))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.genericName)
                            .font(UseTypography.sectionTitle)
                            .foregroundStyle(UseColor.textPrimary)
                        Text(FoodCatalog.category(for: item.normalizedCategoryID).title)
                            .font(UseTypography.supporting)
                            .foregroundStyle(UseColor.textSecondary)
                    }
                }
                .accessibilityElement(children: .combine)
            }

            Section("Details") {
                LabeledContent("Brand") {
                    Text(item.brand ?? "—")
                }
                LabeledContent("Quantity") {
                    Text(quantityText(for: item))
                }
                LabeledContent("Remaining amount") {
                    Text(item.remainingFraction.map {
                        RemainingAmountInput.percentText(for: $0, decimalSeparator: Locale.current.decimalSeparator ?? ".") + "%"
                    } ?? "Unknown")
                }
                Button {
                    isPresentingRemaining = true
                } label: {
                    Label("Edit remaining amount", systemImage: "percent")
                        .frame(minHeight: UseMetrics.minimumTarget)
                }
                .accessibilityIdentifier("edit-remaining-button")
                LabeledContent("Storage") {
                    Text(item.storageUnit?.name ?? "—")
                }
                LabeledContent("Compartment") {
                    Text(item.compartment?.name ?? "Unassigned")
                }
            }

            Section("Recommendation") {
                HStack(spacing: UseSpacing.base) {
                    FreshnessBadge(projection: projection(for: item))
                    if projection(for: item).isFrozenContext {
                        FrozenContextMark()
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                if let date = item.computedRecommendationDate {
                    LabeledContent("Recommended by") {
                        Text(ItemDetailView.formatter.string(from: date))
                    }
                }
                LabeledContent("Basis") {
                    Text(projection(for: item).basis.title)
                }
                LabeledContent("Classification") {
                    Text(projection(for: item).classification.title)
                }
                if let ruleID = item.ruleID {
                    LabeledContent("Rule") {
                        Text(ruleID)
                            .font(UseTypography.supporting)
                    }
                }
                Text(projection(for: item).explanationKey.body)
                    .font(UseTypography.supporting)
                    .foregroundStyle(UseColor.textSecondary)
            }

            Section("Date") {
                if let kind = item.printedDateKind, let date = item.printedDate {
                    LabeledContent("Kind") { Text(kind.title) }
                    LabeledContent("Date") { Text(ItemDetailView.formatter.string(from: date)) }
                    if item.needsReview {
                        LabeledContent("Status") {
                            Text("Review needed")
                                .foregroundStyle(UseColor.useSoon)
                        }
                    }
                } else {
                    LabeledContent("Status") {
                        Text("Review needed")
                            .foregroundStyle(UseColor.useSoon)
                    }
                }
                if let openedAt = item.openedAt {
                    LabeledContent("Opened") {
                        Text(ItemDetailView.formatter.string(from: openedAt))
                    }
                }
                LabeledContent("Added") { Text(ItemDetailView.formatter.string(from: item.addedAt)) }
            }

            Section {
                if canMarkOpened {
                    Button {
                        isPresentingOpenedSheet = true
                    } label: {
                        Label("Mark as opened", systemImage: "clock")
                    }
                    .accessibilityIdentifier("mark-opened-button")
                }

                Button {
                    isPresentingEditor = true
                } label: {
                    Label("Edit", systemImage: "pencil")
                }
                .accessibilityIdentifier("edit-item-button")

                Button(role: .destructive) {
                    router.present(.removalReason(item.id))
                } label: {
                    Label("Remove item", systemImage: "trash")
                }
                .accessibilityIdentifier("remove-item-button")
            }
        }
        .blocksQuickRoutes(isPresentingEditor || isPresentingOpenedSheet || isPresentingRemaining)
        .sheet(isPresented: $isPresentingEditor) {
            ItemEditView(item: item)
        }
        .sheet(isPresented: $isPresentingOpenedSheet) {
            OpenedDateSheet(item: item)
        }
        .sheet(isPresented: $isPresentingRemaining) {
            RemainingAmountEditorView(item: item)
        }
    }

    /// PRD-OPE-003: only a fridge item that has not been opened yet can be
    /// marked as opened. Opening is an event, not a storage edit.
    private var canMarkOpened: Bool {
        guard let item = items.first else { return false }
        return item.openedAt == nil && item.storageUnit?.kind == .fridge
    }

    private func projection(for item: FoodItemRecord) -> FreshnessProjection {
        FreshnessProjector.project(
            item.storedRecommendation,
            now: environment?.clock.now() ?? Date(),
            calendar: .current
        )
    }

    private func quantityText(for item: FoodItemRecord) -> String {
        guard let kind = item.quantityKind, let value = item.quantityValue else {
            return "Unknown"
        }
        let quantity = ItemQuantity(kind: kind, value: value, unit: item.quantityUnitRaw)
        return quantity.displayText ?? "Unknown"
    }

    static let formatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter
    }()
}

extension PrintedDateKind {
    var title: String {
        switch self {
        case .useBy: "Use by"
        case .bestBefore: "Best before"
        case .unknown: "Unknown printed date"
        }
    }
}

#Preview {
    let container = PreviewStore.previewContainer
    let item = try! container.mainContext.fetch(FetchDescriptor<FoodItemRecord>()).first!
    return NavigationStack {
        ItemDetailView(itemID: item.id)
    }
    .environment(AppRouter())
    .environment(RemovalUndoCenter())
    .environment(\.appEnvironment, AppEnvironment.preview())
    .modelContainer(container)
}