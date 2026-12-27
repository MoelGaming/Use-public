//
//  UnitEditorView.swift
//  Use
//
//  Created by Use project contributors on 05/08/2026.
//

import SwiftUI

/// Creates a new fridge/freezer unit, or renames an existing one.
/// PRD-STO-001. Deleting an empty unit happens from the list; non-empty
/// deletion is blocked by the repository.
struct UnitEditorView: View {
    let unit: StorageUnitRecord?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.appEnvironment) private var environment

    @State private var name = ""
    @State private var kind: StorageKind = .fridge
    @State private var startingLayout: StartingLayout = .standardFridge
    @State private var isBusy = false
    @State private var errorMessage: String?

    private var isEditing: Bool { unit != nil }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name", text: $name, prompt: Text(isEditing ? "Rename" : "e.g. Main fridge"))
                        .accessibilityIdentifier("unit-name-field")
                } footer: {
                    Text(isEditing ? "Rename this storage unit." : "A label helps you recognize this fridge or freezer.")
                }

                if !isEditing {
                    Section("Type") {
                        Picker("Type", selection: $kind) {
                            Text("Fridge").tag(StorageKind.fridge)
                            Text("Freezer").tag(StorageKind.freezer)
                        }
                        .pickerStyle(.segmented)
                        .accessibilityLabel("Storage type")
                    }

                    Section {
                        Picker("Starting layout", selection: $startingLayout) {
                            ForEach(StartingLayout.allCases) { layout in
                                Text(layout.title).tag(layout)
                            }
                        }
                        .pickerStyle(.menu)
                        .accessibilityIdentifier("starting-layout-picker")
                    } header: {
                        Text("Starting layout")
                    } footer: {
                        Text("Creates the starting zones for this unit. Zones can be renamed, reordered, or removed later.")
                    }
                }
            }
            .navigationTitle(isEditing ? "Rename storage" : "New storage")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") { save() }
                        .font(UseTypography.button)
                        .disabled(canSave || isBusy)
                        .accessibilityIdentifier("save-storage-button")
                }
            }
            .interactiveDismissDisabled(isBusy)
            .alert("Could not save", isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) { errorMessage = nil }
            } message: {
                Text(errorMessage ?? "")
            }
        }
        .onAppear {
            if let unit {
                name = unit.name
                kind = unit.kind
            }
        }
        .onChange(of: kind) { _, newKind in
            startingLayout = StartingLayout.recommended(for: newKind)
        }
    }

    private var canSave: Bool {
        name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func save() {
        guard let environment else { return }
        isBusy = true
        do {
            if let unit {
                try environment.storageRepository.renameUnit(unit, name: name)
            } else {
                try environment.storageRepository.createUnit(
                    name: name,
                    kind: kind,
                    startingLayout: startingLayout
                )
            }
            dismiss()
        } catch {
            errorMessage = (error as? UseError)?.errorDescription ?? error.localizedDescription
        }
        isBusy = false
    }
}

#Preview {
    UnitEditorView(unit: nil)
        .environment(\.appEnvironment, AppEnvironment.preview())
}