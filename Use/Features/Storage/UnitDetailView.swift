//
//  UnitDetailView.swift
//  Use
//
//  Created by Use project contributors on 05/08/2026.
//

import SwiftData
import SwiftUI

/// One storage unit as a visual map: horizontal zone selector cards plus a
/// responsive item grid with a list-view alternative. Item movement happens
/// here by drag-and-drop, accessible actions, or a Move sheet; layout editing
/// is a separate mode (PRD-STO-003).
struct UnitDetailView: View {
    let unit: StorageUnitRecord

    @Environment(AppRouter.self) private var router
    @Environment(\.appEnvironment) private var environment

    @State private var selectedZone: StorageZoneTarget = .unassigned
    @State private var viewMode: ViewMode = .grid
    @State private var isPresentingCompartmentEditor = false
    @State private var isPresentingManagement = false
    @State private var compartmentToEdit: CompartmentRecord?
    @State private var compartmentToDelete: CompartmentRecord?
    @State private var itemToMove: FoodItemRecord?
    @State private var errorMessage: String?

    enum ViewMode: String, CaseIterable, Identifiable {
        case grid = "Grid"
        case list = "List"

        var id: Self { self }
    }

    var body: some View {
        Group {
            if compartments.isEmpty && unit.items.isEmpty {
                emptyUnit
            } else {
                content
            }
        }
        .navigationTitle(unit.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { toolbarContent }
        .sheet(isPresented: $isPresentingCompartmentEditor) {
            CompartmentEditorView(unit: unit, compartment: nil)
        }
        .sheet(isPresented: $isPresentingManagement) {
            CompartmentManagementSheet(unit: unit)
        }
        .sheet(item: $compartmentToEdit) { compartment in
            CompartmentEditorView(unit: unit, compartment: compartment)
        }
        .sheet(item: $itemToMove) { item in
            ZonePickerSheet(item: item, unit: unit)
        }
        .confirmationDialog(
            "Delete \"\(compartmentToDelete?.name ?? "")\"?",
            isPresented: Binding(
                get: { compartmentToDelete != nil },
                set: { if !$0 { compartmentToDelete = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive) {
                deleteCompartment()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Items must be moved or removed before a zone can be deleted.")
        }
        .alert("Could not delete", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
        .blocksQuickRoutes(isPresentingCompartmentEditor || isPresentingManagement || compartmentToEdit != nil || compartmentToDelete != nil || itemToMove != nil || errorMessage != nil)
        .navigationDestination(for: FoodItemRecord.self) { item in
            ItemDetailView(itemID: item.id)
        }
        .onAppear { validateSelection() }
        .onChange(of: unit.modifiedAt) { _, _ in validateSelection() }
    }

    // MARK: Content

    private var content: some View {
        VStack(spacing: 0) {
            ZoneSelectorView(
                zones: zones,
                selected: $selectedZone,
                onDropItem: { itemID, target in move(itemID, to: target) },
                onRename: { id in
                    compartmentToEdit = compartments.first { $0.id == id }
                },
                onDelete: { id in
                    compartmentToDelete = compartments.first { $0.id == id }
                }
            )

            selectedZoneHeader

            Group {
                if items(in: selectedZone).isEmpty {
                    ZoneEmptyState(zoneName: selectedZoneName)
                        .frame(maxWidth: .infinity)
                } else {
                    switch viewMode {
                    case .grid:
                        ZoneItemGrid(
                            items: items(in: selectedZone),
                            zones: zones,
                            target: selectedZone,
                            onDropItem: { itemID, zone in move(itemID, to: zone) }
                        )
                    case .list:
                        ZoneItemList(
                            items: items(in: selectedZone),
                            zones: zones,
                            target: selectedZone,
                            onDropItem: { itemID, zone in move(itemID, to: zone) },
                            onMoveRequest: { item in itemToMove = item }
                        )
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private var selectedZoneHeader: some View {
        HStack(spacing: UseSpacing.cardSpacing) {
            VStack(alignment: .leading, spacing: 2) {
                Text(selectedZoneName)
                    .font(UseTypography.sectionTitle)
                    .foregroundStyle(UseColor.textPrimary)
                if let zone = zones.first(where: { $0.target == selectedZone }) {
                    HStack(spacing: 6) {
                        Text("\(zone.count) item\(zone.count == 1 ? "" : "s")")
                            .font(UseTypography.supporting)
                            .foregroundStyle(UseColor.textSecondary)
                        if zone.urgentCount > 0 {
                            Label("\(zone.urgentCount) need attention", systemImage: "exclamationmark.triangle.fill")
                                .font(UseTypography.supporting)
                                .foregroundStyle(UseColor.useSoon)
                        }
                    }
                }
            }
            Spacer()
            Picker("View", selection: $viewMode) {
                ForEach(ViewMode.allCases) { mode in
                    Text(mode.rawValue).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .frame(width: 170)
            .accessibilityLabel("Item view")
        }
        .padding(.horizontal, UseSpacing.gutter)
        .padding(.vertical, UseSpacing.base)
    }

    private var emptyUnit: some View {
        ContentUnavailableView {
            Label("No zones yet", systemImage: "square.3.layers.3d")
        } description: {
            Text("Add a zone, or use Edit layout to arrange the storage.")
        } actions: {
            Button {
                isPresentingCompartmentEditor = true
            } label: {
                Label("Add compartment", systemImage: "plus")
            }
            .accessibilityIdentifier("add-first-compartment-button")
        }
    }

    // MARK: Toolbar

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            Button {
                router.present(.editLayout(unit.id))
            } label: {
                Image(systemName: "rectangle.3.group")
                    .frame(minWidth: UseMetrics.minimumTarget, minHeight: UseMetrics.minimumTarget)
            }
            .accessibilityLabel("Edit layout")
            .accessibilityIdentifier("edit-layout-button")
        }
        ToolbarItem(placement: .topBarTrailing) {
            Button {
                isPresentingCompartmentEditor = true
            } label: {
                Image(systemName: "plus")
                    .frame(minWidth: UseMetrics.minimumTarget, minHeight: UseMetrics.minimumTarget)
            }
            .accessibilityLabel("Add compartment")
            .accessibilityIdentifier("add-compartment-button")
        }
        ToolbarItem(placement: .topBarTrailing) {
            Menu {
                Button {
                    isPresentingManagement = true
                } label: {
                    Label("Manage zones", systemImage: "list.bullet.rectangle")
                }
            } label: {
                Image(systemName: "ellipsis.circle")
                    .frame(minWidth: UseMetrics.minimumTarget, minHeight: UseMetrics.minimumTarget)
            }
            .accessibilityLabel("More storage options")
        }
    }

    // MARK: Derived data

    private var compartments: [CompartmentRecord] {
        unit.compartments.sorted { $0.sortIndex < $1.sortIndex }
    }

    private var zones: [StorageZoneInfo] {
        let now = environment?.clock.now() ?? Date()
        var result = compartments.map { compartment in
            StorageZoneInfo(
                target: .compartment(compartment.id),
                name: compartment.name,
                systemImage: symbol(for: compartment.kind),
                count: compartment.items.count,
                urgentCount: compartment.items.filter { isAttention($0, now: now) }.count
            )
        }
        let unassigned = unassignedItems
        result.append(StorageZoneInfo(
            target: .unassigned,
            name: "Unassigned",
            systemImage: "square.dashed",
            count: unassigned.count,
            urgentCount: unassigned.filter { isAttention($0, now: now) }.count
        ))
        return result
    }

    private var unassignedItems: [FoodItemRecord] {
        unit.items.filter { $0.compartment == nil }
    }

    private func items(in target: StorageZoneTarget) -> [FoodItemRecord] {
        switch target {
        case .unassigned:
            return unassignedItems
        case .compartment(let id):
            return (compartments.first { $0.id == id }?.items ?? [])
                .sorted(by: FoodItemRecord.placementPrecedes)
        }
    }

    private var selectedZoneName: String {
        if case .compartment(let id) = selectedZone {
            return compartments.first { $0.id == id }?.name ?? "Zone"
        }
        return "Unassigned"
    }

    private func symbol(for kind: CompartmentKind) -> String {
        switch kind {
        case .shelf: "square.stack.3d.up"
        case .drawer: "tray"
        case .doorShelf: "door.left.hand.open"
        case .freezerDrawer: "snowflake"
        case .custom: "square.dashed"
        }
    }

    /// PRD-MAP-005: an item demands attention by freshness, never by color.
    private func isAttention(_ item: FoodItemRecord, now: Date) -> Bool {
        let projection = FreshnessProjector.project(
            item.storedRecommendation,
            now: now,
            calendar: .current
        )
        switch projection.state {
        case .fresh: return false
        case .useSoon, .dueToday, .pastRecommendation, .requiresReview: return true
        }
    }

    /// Keeps the selected zone valid when zones are created or deleted, and
    /// prefers the first real zone when the unassigned area is empty.
    private func validateSelection() {
        guard zones.contains(where: { $0.target == selectedZone }) else {
            selectedZone = zones.first?.target ?? .unassigned
            return
        }
        if selectedZone == .unassigned, !compartments.isEmpty, unassignedItems.isEmpty {
            selectedZone = zones.first?.target ?? .unassigned
        }
    }

    // MARK: Actions

    /// PRD-MAP-002/003: the single movement path for every gesture. A failed
    /// drop returns false so the drag restores the original location.
    @discardableResult
    private func move(_ itemID: UUID, to target: StorageZoneTarget) -> Bool {
        guard let environment, let item = unit.items.first(where: { $0.id == itemID }) else {
            return false
        }
        do {
            try environment.storageRepository.moveItem(item, to: compartment(for: target))
            environment.hapticFeedback.dropAccepted()
            return true
        } catch {
            environment.hapticFeedback.dropRejected()
            return false
        }
    }

    private func compartment(for target: StorageZoneTarget) -> CompartmentRecord? {
        if case .compartment(let id) = target {
            return compartments.first { $0.id == id }
        }
        return nil
    }

    private func deleteCompartment() {
        guard let environment, let compartmentToDelete else { return }
        do {
            try environment.storageRepository.deleteCompartment(compartmentToDelete)
        } catch let error as UseError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
        self.compartmentToDelete = nil
    }
}

/// Compact item row reused across storage surfaces.
struct ItemListRow: View {
    let item: FoodItemRecord

    var body: some View {
        HStack(spacing: UseSpacing.cardSpacing) {
            Image(systemName: FoodCatalog.category(for: item.normalizedCategoryID).systemImage)
                .font(.system(size: 18))
                .foregroundStyle(UseColor.fresh)
                .frame(width: 36, height: 36)
                .background(UseColor.freshTint, in: RoundedRectangle(cornerRadius: 12))

            VStack(alignment: .leading, spacing: 2) {
                Text(item.genericName)
                    .font(UseTypography.bodyBold)
                    .foregroundStyle(UseColor.textPrimary)
                if let location = item.compartment?.name {
                    Text(location)
                        .font(UseTypography.supporting)
                        .foregroundStyle(UseColor.textSecondary)
                }
            }
            Spacer()
            DateBadge(item: item)
        }
        .contentShape(Rectangle())
    }
}

/// Non-color date badge: text always carries the meaning.
struct DateBadge: View {
    let item: FoodItemRecord

    var body: some View {
        if item.needsReview {
            Text("Review")
                .font(UseTypography.countdown)
                .foregroundStyle(UseColor.textPrimary)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(UseColor.useSoonTint, in: Capsule())
                .accessibilityLabel("Needs review, no confirmed date")
        } else if let date = item.computedRecommendationDate {
            Text(DateBadge.formatter.string(from: date))
                .font(UseTypography.countdown)
                .foregroundStyle(DateBadge.color(for: item))
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(DateBadge.tint(for: item), in: Capsule())
                .accessibilityLabel("\(item.recommendationBasis.label), \(DateBadge.formatter.string(from: date))")
        }
    }

    static let formatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .short
        formatter.timeStyle = .none
        return formatter
    }()

    private static func color(for item: FoodItemRecord) -> Color {
        guard let date = item.computedRecommendationDate else { return UseColor.textPrimary }
        let isPast = date < Calendar.current.startOfDay(for: Date())
        return isPast ? UseColor.pastRecommendation : UseColor.fresh
    }

    private static func tint(for item: FoodItemRecord) -> Color {
        guard let date = item.computedRecommendationDate else { return UseColor.useSoonTint }
        let isPast = date < Calendar.current.startOfDay(for: Date())
        return isPast ? UseColor.pastRecommendationTint : UseColor.freshTint
    }
}

extension RecommendationBasis {
    /// Human-readable basis label for accessibility and details.
    var label: String {
        switch self {
        case .printedUseBy: "Use by"
        case .printedBestBefore: "Best before"
        case .openedEstimate: "Opened estimate"
        case .freezerQualityEstimate: "Freezer quality estimate"
        case .manual: "Manual"
        case .categoryEstimate: "Category estimate"
        case .requiresReview: "Requires review"
        }
    }
}

#Preview {
    let container = PreviewStore.previewContainer
    let unit = try! container.mainContext.fetch(FetchDescriptor<StorageUnitRecord>(sortBy: [SortDescriptor(\.sortIndex)])).first!
    return NavigationStack {
        UnitDetailView(unit: unit)
    }
    .environment(AppRouter())
    .environment(\.appEnvironment, AppEnvironment.preview())
    .modelContainer(container)
}