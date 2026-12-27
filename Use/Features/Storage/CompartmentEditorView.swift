//
//  CompartmentEditorView.swift
//  Use
//
//  Created by Use project contributors on 05/08/2026.
//

import SwiftData
import SwiftUI

/// Creates a compartment from a simple initial layout template, or renames an
/// existing one. Templates are deterministic stacked rows; the free-form
/// layout editor is milestone 4. PRD-STO-002.
struct CompartmentEditorView: View {
    let unit: StorageUnitRecord
    let compartment: CompartmentRecord?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.appEnvironment) private var environment

    @State private var name = ""
    @State private var kind: CompartmentKind = .shelf
    @State private var isBusy = false
    @State private var errorMessage: String?

    private var isEditing: Bool { compartment != nil }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name", text: $name, prompt: Text("e.g. Top shelf"))
                        .accessibilityIdentifier("compartment-name-field")
                } footer: {
                    Text(isEditing ? "Rename this compartment." : "The compartment is placed as a full-width row at the bottom of the current layout. Reposition it in Edit layout.")
                }

                if !isEditing {
                    Section("Layout template") {
                        Picker("Template", selection: $kind) {
                            ForEach(CompartmentKind.allCases, id: \.self) { templateKind in
                                Text(LayoutTemplates.defaultName(for: templateKind)).tag(templateKind)
                            }
                        }
                        .pickerStyle(.menu)
                        .accessibilityLabel("Layout template")
                        Text("\(LayoutTemplates.defaultName(for: kind)) — full-width row")
                            .font(UseTypography.supporting)
                            .foregroundStyle(UseColor.textSecondary)
                    }
                }
            }
            .navigationTitle(isEditing ? "Rename compartment" : "New compartment")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") { save() }
                        .font(UseTypography.button)
                        .disabled(canSave || isBusy)
                        .accessibilityIdentifier("save-compartment-button")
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
            if let compartment {
                name = compartment.name
                kind = compartment.kind
            }
        }
    }

    private var canSave: Bool {
        name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func save() {
        guard let environment else { return }
        isBusy = true
        do {
            if let compartment {
                try environment.storageRepository.renameCompartment(compartment, name: name)
            } else {
                _ = try environment.storageRepository.createCompartment(name: name, kind: kind, in: unit)
            }
            dismiss()
        } catch {
            errorMessage = (error as? UseError)?.errorDescription ?? error.localizedDescription
        }
        isBusy = false
    }
}

#Preview {
    let container = PreviewStore.previewContainer
    let unit = try! container.mainContext.fetch(FetchDescriptor<StorageUnitRecord>(sortBy: [SortDescriptor(\.sortIndex)])).first!
    return CompartmentEditorView(unit: unit, compartment: nil)
        .environment(\.appEnvironment, AppEnvironment.preview())
        .modelContainer(container)
}