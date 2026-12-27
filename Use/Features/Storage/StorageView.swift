//
//  StorageView.swift
//  Use
//
//  Created by Use project contributors on 04/08/2026.
//

import SwiftData
import SwiftUI

/// Storage units and compartments management. Units can be created, renamed,
/// reordered, and deleted; deletion is blocked while items remain
/// (PRD-STO-001..004). The undo banner for removals is available here.
struct StorageView: View {
    @Environment(AppRouter.self) private var router
    @Environment(\.appEnvironment) private var environment

    @Query(sort: \StorageUnitRecord.sortIndex) private var units: [StorageUnitRecord]

    @State private var isPresentingUnitEditor = false
    @State private var unitToEdit: StorageUnitRecord?
    @State private var unitToDelete: StorageUnitRecord?
    @State private var errorMessage: String?
    @State private var orderedUnits: [StorageUnitRecord] = []

    var body: some View {
        NavigationStack {
            Group {
                if orderedUnits.isEmpty {
                    ContentUnavailableView {
                        Label("No storage yet", systemImage: "refrigerator")
                    } description: {
                        Text("Create a fridge and a freezer to start tracking food.")
                    } actions: {
                        Button {
                            isPresentingUnitEditor = true
                        } label: {
                            Label("Add fridge or freezer", systemImage: "plus")
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(UseColor.ctaBlack)
                        .accessibilityIdentifier("add-first-unit-button")
                    }
                } else {
                    List {
                        ForEach(orderedUnits) { unit in
                            NavigationLink(value: unit) {
                                UnitRow(unit: unit)
                            }
                            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                Button("Delete", role: .destructive) {
                                    unitToDelete = unit
                                }
                                Button("Rename") {
                                    unitToEdit = unit
                                }
                            }
                        }
                        .onMove(perform: moveUnits)
                    }
                    .navigationDestination(for: StorageUnitRecord.self) { unit in
                        UnitDetailView(unit: unit)
                    }
                }
            }
            .navigationTitle("Storage")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    EditButton()
                }
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink {
                        InventorySearchView()
                    } label: {
                        Image(systemName: "magnifyingglass")
                            .frame(minWidth: UseMetrics.minimumTarget, minHeight: UseMetrics.minimumTarget)
                    }
                    .accessibilityLabel("Find food")
                    .accessibilityIdentifier("inventory-search-button")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button {
                            router.present(.addItem)
                        } label: {
                            Label("Add item", systemImage: "plus.circle")
                        }
                        Button {
                            isPresentingUnitEditor = true
                        } label: {
                            Label("Add fridge or freezer", systemImage: "refrigerator")
                        }
                    } label: {
                        Image(systemName: "plus")
                            .frame(minWidth: UseMetrics.minimumTarget, minHeight: UseMetrics.minimumTarget)
                    }
                    .accessibilityLabel("Add")
                    .accessibilityIdentifier("storage-add-menu")
                }
            }
            .sheet(isPresented: $isPresentingUnitEditor) {
                UnitEditorView(unit: nil)
            }
            .sheet(item: $unitToEdit) { unit in
                UnitEditorView(unit: unit)
            }
            .confirmationDialog(
                "Delete \"\(unitToDelete?.name ?? "")\"?",
                isPresented: Binding(
                    get: { unitToDelete != nil },
                    set: { if !$0 { unitToDelete = nil } }
                ),
                titleVisibility: .visible
            ) {
                Button("Delete", role: .destructive) { deleteUnit() }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Items must be moved or removed before a storage unit can be deleted.")
            }
            .alert("Could not delete", isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) { errorMessage = nil }
            } message: {
                Text(errorMessage ?? "")
            }
            .blocksQuickRoutes(isPresentingUnitEditor || unitToEdit != nil || unitToDelete != nil || errorMessage != nil)
            .removalUndoBanner()
            .task { orderedUnits = units }
            .onChange(of: units) { _, newUnits in
                orderedUnits = newUnits
            }
        }
    }

    private func moveUnits(from source: IndexSet, to destination: Int) {
        guard let environment else { return }
        var reordered = orderedUnits
        reordered.move(fromOffsets: source, toOffset: destination)
        orderedUnits = reordered
        do {
            try environment.storageRepository.reorderUnits(reordered)
        } catch {
            errorMessage = (error as? UseError)?.errorDescription ?? error.localizedDescription
        }
    }

    private func deleteUnit() {
        guard let environment, let unitToDelete else { return }
        do {
            try environment.storageRepository.deleteUnit(unitToDelete)
        } catch let error as UseError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
        self.unitToDelete = nil
    }
}

private struct UnitRow: View {
    let unit: StorageUnitRecord

    var body: some View {
        HStack(spacing: UseSpacing.cardSpacing) {
            Image(systemName: unit.kind == .freezer ? "snowflake" : "refrigerator")
                .font(.system(size: 20))
                .foregroundStyle(UseColor.fresh)
                .frame(width: 36, height: 36)
                .background(UseColor.freshTint, in: RoundedRectangle(cornerRadius: 12))
            VStack(alignment: .leading, spacing: 2) {
                Text(unit.name)
                    .font(UseTypography.bodyBold)
                    .foregroundStyle(UseColor.textPrimary)
                Text("\(unit.compartments.count) compartments · \(unit.items.count) items")
                    .font(UseTypography.supporting)
                    .foregroundStyle(UseColor.textSecondary)
                    .accessibilityLabel("\(unit.compartments.count) compartments, \(unit.items.count) items")
            }
        }
        .contentShape(Rectangle())
    }
}

#Preview {
    StorageView()
        .environment(AppRouter())
        .environment(RemovalUndoCenter())
        .environment(\.appEnvironment, AppEnvironment.preview())
        .modelContainer(PreviewStore.previewContainer)
}