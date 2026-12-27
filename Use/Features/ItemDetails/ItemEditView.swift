//
//  ItemEditView.swift
//  Use
//
//  Created by Use project contributors on 05/08/2026.
//

import SwiftData
import SwiftUI

/// Edit flow for an existing item. Reuses the add-item field set but
/// pre-fills from the current record and updates in place.
struct ItemEditView: View {
    let item: FoodItemRecord

    @Environment(\.dismiss) private var dismiss
    @Environment(\.appEnvironment) private var environment

    @Query(sort: \StorageUnitRecord.sortIndex) private var units: [StorageUnitRecord]
    @State private var draft = AddItemDraft()
    @State private var errorMessage: String?
    @State private var nameErrorHidden = true
    @State private var hasLoadedDraft = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Food") {
                    TextField("What is it?", text: $draft.genericName)
                        .accessibilityIdentifier("food-name-field")
                    Picker("Category", selection: $draft.categoryID) {
                        if !FoodCatalog.categories.contains(where: { $0.id == draft.categoryID }) {
                            Text("Other (saved category)").tag(draft.categoryID)
                        }
                        ForEach(FoodCatalog.categories) { category in
                            Text(category.title).tag(category.id)
                        }
                    }
                    .accessibilityIdentifier("edit-category-picker")
                    if !nameErrorHidden {
                        Text("A name is required.")
                            .font(UseTypography.supporting)
                            .foregroundStyle(UseColor.pastRecommendation)
                    }
                }

                Section("Details (optional)") {
                    TextField("Brand", text: $draft.brand)
                        .accessibilityIdentifier("brand-field")
                    Toggle("Add quantity", isOn: $draft.hasQuantity)
                    if draft.hasQuantity {
                        Picker("Quantity type", selection: $draft.quantityKind) {
                            ForEach(QuantityKind.allCases, id: \.self) { kind in
                                Text(kind.title).tag(kind)
                            }
                        }
                        .pickerStyle(.segmented)
                        HStack {
                            TextField("Amount", text: $draft.quantityValue)
                                .keyboardType(.decimalPad)
                                .accessibilityIdentifier("quantity-value-field")
                            TextField("Unit", text: $draft.quantityUnit, prompt: Text("e.g. g, ml, pieces"))
                                .accessibilityIdentifier("quantity-unit-field")
                        }
                    }
                }

                Section("Storage") {
                    Picker("Storage unit", selection: storageSelection) {
                        ForEach(units) { unit in
                            Text(unit.name).tag(Optional(unit.id))
                        }
                    }
                    Picker("Compartment", selection: $draft.selectedCompartmentID) {
                        Text("Unassigned").tag(UUID?.none)
                        ForEach(availableCompartments) { compartment in
                            Text(compartment.name).tag(Optional(compartment.id))
                        }
                    }
                }

                Section("When should it be noticed?") {
                    Picker("Date", selection: $draft.dateMode) {
                        ForEach(AddItemDraft.DateMode.allCases) { mode in
                            Text(mode.title).tag(mode)
                        }
                    }
                    .pickerStyle(.menu)
                    if draft.dateMode == .manual {
                        DatePicker("Date", selection: $draft.manualDate, displayedComponents: .date)
                        Picker("Kind", selection: $draft.manualKind) {
                            ForEach(PrintedDateKind.allCases, id: \.self) { kind in
                                Text(kind.title).tag(kind)
                            }
                        }
                    }
                }

                Section("Recommendation after saving") {
                    Text("Changing the category can change an estimate. Your printed date is kept unless you edit it above. Opening, freezing and manual recommendation dates are preserved.")
                        .font(UseTypography.supporting)
                        .foregroundStyle(UseColor.textSecondary)
                    if let preview = recommendationPreview {
                        if let date = preview.date {
                            LabeledContent("Recommended by") {
                                Text(date, format: .dateTime.day().month().year())
                            }
                        } else {
                            Text("Review needed")
                        }
                        LabeledContent("Basis", value: preview.basis.title)
                        Text(preview.explanationKey.body)
                            .font(UseTypography.supporting)
                            .foregroundStyle(UseColor.textSecondary)
                    }
                }
            }
            .navigationTitle("Edit item")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") { save() }
                        .font(UseTypography.button)
                        .accessibilityIdentifier("save-edit-button")
                }
            }
            .alert("Could not save changes", isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) { errorMessage = nil }
            } message: {
                Text(errorMessage ?? "")
            }
            .onAppear { loadDraft() }
        }
    }

    /// Only a user changing units clears the compartment. Loading an
    /// existing draft never silently unassigns its saved compartment.
    private var storageSelection: Binding<UUID?> {
        Binding(get: { draft.selectedUnitID }, set: { value in
            guard value != draft.selectedUnitID else { return }
            draft.selectedUnitID = value
            draft.selectedCompartmentID = nil
        })
    }

    private var recommendationPreview: ShelfLifeRecommendation? {
        guard hasLoadedDraft, let selectedUnit, let environment else { return nil }
        return environment.shelfLifeEngine.recommendation(for: ShelfLifeInput(
            categoryID: draft.categoryID,
            storageKind: selectedUnit.kind,
            addedAt: item.addedAt,
            frozenAt: item.frozenAt,
            printedDate: draft.dateMode == .manual ? draft.manualDate : nil,
            printedDateKind: draft.dateMode == .manual ? draft.manualKind : nil,
            openedAt: item.openedAt,
            manualRecommendationDate: item.manualRecommendationDate,
            ruleset: environment.ruleset,
            now: environment.clock.now(),
            calendar: .current
        ))
    }

    private var availableCompartments: [CompartmentRecord] {
        guard let unit = selectedUnit else { return [] }
        return unit.compartments.sorted { $0.sortIndex < $1.sortIndex }
    }

    private var selectedUnit: StorageUnitRecord? {
        units.first { $0.id == draft.selectedUnitID }
    }

    private func loadDraft() {
        guard !hasLoadedDraft else { return }
        hasLoadedDraft = true
        draft.genericName = item.genericName
        draft.categoryID = item.normalizedCategoryID
        draft.brand = item.brand ?? ""
        draft.selectedUnitID = item.storageUnit?.id
        draft.selectedCompartmentID = item.compartment?.id
        draft.hasQuantity = item.quantityKind != nil
        draft.quantityKind = item.quantityKind ?? .count
        draft.quantityValue = item.quantityValue.map(String.init(describing:)) ?? ""
        draft.quantityUnit = item.quantityUnitRaw ?? ""
        if let date = item.printedDate {
            draft.dateMode = .manual
            draft.manualDate = date
            draft.manualKind = item.printedDateKind ?? .unknown
        } else {
            draft.dateMode = .reviewLater
        }
    }

    private func save() {
        let name = draft.genericName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else {
            nameErrorHidden = false
            return
        }
        nameErrorHidden = true
        guard let environment, let selectedUnit else {
            errorMessage = UseError.invalidSelection.errorDescription
            return
        }
        do {
            let quantity: ItemQuantity?
            if draft.hasQuantity {
                quantity = try ItemQuantity.make(
                    kind: draft.quantityKind,
                    valueText: draft.quantityValue,
                    unit: draft.quantityUnit
                )
            } else {
                quantity = nil
            }
            let compartment = availableCompartments.first { $0.id == draft.selectedCompartmentID }
            guard draft.selectedCompartmentID == nil || compartment != nil else {
                throw UseError.invalidSelection
            }
            let dateChoice: ItemDateChoice = draft.dateMode == .manual
                ? .manual(date: draft.manualDate, kind: draft.manualKind)
                : .reviewLater
            try environment.foodRepository.updateItem(
                item,
                genericName: draft.genericName,
                categoryID: draft.categoryID,
                brand: draft.brand.isEmpty ? nil : draft.brand,
                storageUnit: selectedUnit,
                compartment: compartment,
                quantity: quantity,
                dateChoice: dateChoice,
                frozenAt: item.frozenAt,
                manualRecommendationDate: item.manualRecommendationDate
            )
            dismiss()
        } catch {
            errorMessage = (error as? UseError)?.errorDescription ?? error.localizedDescription
        }
    }
}

#Preview {
    let container = PreviewStore.previewContainer
    let item = try! container.mainContext.fetch(FetchDescriptor<FoodItemRecord>()).first!
    return ItemEditView(item: item)
        .environment(\.appEnvironment, AppEnvironment.preview())
        .modelContainer(container)
}