import SwiftData
import SwiftUI

/// Non-blocking, local-first setup. Every create action uses the existing
/// transaction-backed repository. Returning later reads saved units/items
/// instead of replaying writes; a canceled item cannot mark setup complete.
struct SetupGuideView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.appEnvironment) private var environment
    @AppStorage(LocalSetupPreferences.completedKey) private var completed = false
    @Query(sort: \StorageUnitRecord.sortIndex) private var units: [StorageUnitRecord]
    @Query private var items: [FoodItemRecord]
    @State private var addingItem = false
    @State private var editingUnit: StorageUnitRecord?
    @State private var editingCompartment: CompartmentRecord?
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            List {
                Section("Welcome to Use") {
                    Text("Keep track of your fridge and freezer, find food that needs attention, and waste less.")
                    Label("No account needed. Your inventory stays on this device.", systemImage: "lock.shield")
                    Text("Camera and reminder permissions are optional and only requested when you choose those features.")
                        .foregroundStyle(UseColor.textSecondary)
                }
                Section("1. Set up your storage") {
                    ForEach(units) { unit in
                        Button {
                            editingUnit = unit
                        } label: {
                            Label("Manage zones in \(unit.name)", systemImage: "square.grid.2x2")
                                .frame(minHeight: UseMetrics.minimumTarget)
                        }
                        ForEach(unit.compartments.sorted { $0.sortIndex < $1.sortIndex }) { compartment in
                            Button {
                                editingCompartment = compartment
                            } label: {
                                Label("Rename \(compartment.name)", systemImage: "pencil")
                                    .frame(minHeight: UseMetrics.minimumTarget)
                            }
                            .accessibilityLabel("Rename \(compartment.name) in \(unit.name)")
                        }
                    }
                    if !units.contains(where: { $0.kind == .fridge }) {
                        Button {
                            createUnit(.fridge)
                        } label: {
                            Label("Create standard fridge", systemImage: "refrigerator")
                                .frame(minHeight: UseMetrics.minimumTarget)
                        }
                        .accessibilityIdentifier("setup-create-fridge")
                    }
                    if !units.contains(where: { $0.kind == .freezer }) {
                        Button {
                            createUnit(.freezer)
                        } label: {
                            Label("Create standard freezer", systemImage: "snowflake")
                                .frame(minHeight: UseMetrics.minimumTarget)
                        }
                        .accessibilityIdentifier("setup-create-freezer")
                    }
                    Text("Create either or both. Starting zones can be renamed here or customized later in Storage.")
                        .font(UseTypography.supporting)
                        .foregroundStyle(UseColor.textSecondary)
                }
                Section("2. Add your first food") {
                    if items.isEmpty {
                        Button {
                            addingItem = true
                        } label: {
                            Label("Add your first item", systemImage: "plus.circle")
                                .frame(minHeight: UseMetrics.minimumTarget)
                        }
                        .disabled(units.isEmpty)
                        .accessibilityIdentifier("setup-first-item")
                        Text("Enter it manually or use the optional scanner. Nothing is added until you confirm Save.")
                            .font(UseTypography.supporting)
                    } else {
                        Label("You have food in your inventory.", systemImage: "checkmark.circle.fill")
                    }
                }
                Section {
                    Button(items.isEmpty ? "Skip remaining setup" : "Finish setup") {
                        completed = true
                        dismiss()
                    }
                    .frame(minHeight: UseMetrics.minimumTarget)
                    .accessibilityIdentifier("setup-finish")
                } footer: {
                    Text("You can reopen this guide from Settings at any time. Your saved storage and items are kept.")
                }
            }
            .navigationTitle("Get started")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Close") { dismiss() }
                        .accessibilityIdentifier("setup-close")
                }
            }
            .sheet(isPresented: $addingItem) {
                AddItemView()
            }
            .sheet(item: $editingUnit) { unit in
                CompartmentManagementSheet(unit: unit)
            }
            .sheet(item: $editingCompartment) { compartment in
                if let unit = compartment.storageUnit {
                    CompartmentEditorView(unit: unit, compartment: compartment)
                }
            }
            .onChange(of: items.count) { oldCount, newCount in
                if oldCount == 0 && newCount > 0 { completed = true }
            }
            .alert("Could not create storage", isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) { errorMessage = nil }
            } message: {
                Text(errorMessage ?? "")
            }
        }
        .presentationDragIndicator(.visible)
    }

    private func createUnit(_ kind: StorageKind) {
        guard let environment else {
            errorMessage = "Storage is not available."
            return
        }
        do {
            // Re-read the repository: even rapid taps cannot create the same
            // guided template twice while the query is catching up.
            let currentUnits = try environment.storageRepository.units()
            guard !currentUnits.contains(where: { $0.kind == kind }) else { return }
            _ = try environment.storageRepository.createUnit(
                name: kind == .fridge ? "Fridge" : "Freezer",
                kind: kind,
                startingLayout: StartingLayout.recommended(for: kind)
            )
        } catch {
            errorMessage = (error as? UseError)?.errorDescription ?? error.localizedDescription
        }
    }
}
