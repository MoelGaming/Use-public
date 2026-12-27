//
//  CompartmentManagementSheet.swift
//  Use
//
//  Created by Use project contributors on 05/08/2026.
//

import SwiftData
import SwiftUI

/// PRD-STO-002: add, rename, reorder, and remove zones in one accessible list.
/// Deletion of an occupied zone is blocked by the repository until items are
/// moved or removed (PRD-STO-004).
struct CompartmentManagementSheet: View {
    let unit: StorageUnitRecord

    @Environment(\.dismiss) private var dismiss
    @Environment(\.appEnvironment) private var environment

    @State private var ordered: [CompartmentRecord] = []
    @State private var compartmentToEdit: CompartmentRecord?
    @State private var compartmentToDelete: CompartmentRecord?
    @State private var isPresentingAdd = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    if ordered.isEmpty {
                        Text("No zones yet. Add one to organize items.")
                            .font(UseTypography.supporting)
                            .foregroundStyle(UseColor.textSecondary)
                    } else {
                        ForEach(ordered) { compartment in
                            HStack(spacing: UseSpacing.cardSpacing) {
                                Image(systemName: symbol(for: compartment.kind))
                                    .font(.system(size: 20))
                                    .foregroundStyle(UseColor.fresh)
                                    .frame(width: 36, height: 36)
                                    .background(UseColor.freshTint, in: RoundedRectangle(cornerRadius: 12))
                                Text(compartment.name)
                                    .font(UseTypography.body)
                                    .foregroundStyle(UseColor.textPrimary)
                                Spacer()
                                Text("\(compartment.items.count)")
                                    .font(UseTypography.countdown)
                                    .foregroundStyle(UseColor.textSecondary)
                                    .accessibilityLabel("\(compartment.items.count) items")
                            }
                            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                Button("Delete", role: .destructive) {
                                    compartmentToDelete = compartment
                                }
                                Button("Rename") {
                                    compartmentToEdit = compartment
                                }
                            }
                        }
                        .onMove(perform: moveCompartments)
                    }
                } footer: {
                    Text("Drag handles to reorder. Occupied zones cannot be deleted until their items are moved.")
                }
            }
            .navigationTitle("Zones")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Done") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    EditButton()
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        isPresentingAdd = true
                    } label: {
                        Image(systemName: "plus")
                            .frame(minWidth: UseMetrics.minimumTarget, minHeight: UseMetrics.minimumTarget)
                    }
                    .accessibilityLabel("Add compartment")
                    .accessibilityIdentifier("manage-add-compartment-button")
                }
            }
            .sheet(isPresented: $isPresentingAdd) {
                CompartmentEditorView(unit: unit, compartment: nil)
            }
            .sheet(item: $compartmentToEdit) { compartment in
                CompartmentEditorView(unit: unit, compartment: compartment)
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
            .task { refresh() }
            .onChange(of: unit.modifiedAt) { _, _ in refresh() }
        }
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

    private func refresh() {
        ordered = unit.compartments.sorted { $0.sortIndex < $1.sortIndex }
    }

    private func moveCompartments(from source: IndexSet, to destination: Int) {
        guard let environment else { return }
        var reordered = ordered
        reordered.move(fromOffsets: source, toOffset: destination)
        ordered = reordered
        do {
            try environment.storageRepository.reorderCompartments(in: unit, ordered: reordered)
        } catch {
            errorMessage = (error as? UseError)?.errorDescription ?? error.localizedDescription
        }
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

#Preview {
    let container = PreviewStore.previewContainer
    let unit = try! container.mainContext.fetch(FetchDescriptor<StorageUnitRecord>(sortBy: [SortDescriptor(\.sortIndex)])).first!
    return CompartmentManagementSheet(unit: unit)
        .environment(\.appEnvironment, AppEnvironment.preview())
        .modelContainer(container)
}