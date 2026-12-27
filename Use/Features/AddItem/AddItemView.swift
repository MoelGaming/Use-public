//
//  AddItemView.swift
//  Use
//
//  Created by Use project contributors on 05/08/2026.
//

import SwiftData
import SwiftUI

/// Draft state for manual entry. No partial persistent record exists before
/// confirmation. See `docs/ARCHITECTURE.md` section 9.
struct AddItemDraft {
    var genericName = ""
    var categoryID = "unknown"
    var brand = ""

    var hasQuantity = false
    var quantityKind: QuantityKind = .count
    var quantityValue = ""
    var quantityUnit = ""

    var selectedUnitID: UUID?
    var selectedCompartmentID: UUID?

    /// Filled by the scan flow (Implementation 5). Scanned dates reuse
    /// `ItemDateChoice.manual` so date semantics stay distinct.
    var barcode: String?
    var scannedProduct: ProductLookupResult?

    enum DateMode: String, CaseIterable, Identifiable {
        case reviewLater
        case manual
        var id: Self { self }
        var title: String {
            switch self {
            case .reviewLater: "No date yet — review later"
            case .manual: "I know a date"
            }
        }
    }

    var dateMode: DateMode = .reviewLater
    var manualDate = Date()
    var manualKind: PrintedDateKind = .useBy

    /// Builds a draft from a completed scan. The date stays an explicit manual
    /// choice so nothing is silently confirmed.
    static func from(_ outcome: ScanOutcome) -> AddItemDraft {
        var draft = AddItemDraft()
        draft.applyScan(outcome)
        return draft
    }

    /// A scan replaces product-specific information, while location remains
    /// the user's selected destination. A skipped date cannot inherit the
    /// previous product's date.
    mutating func applyScan(_ outcome: ScanOutcome) {
        if let barcode, barcode != outcome.barcode {
            resetQuantity()
        }
        genericName = outcome.genericName
        categoryID = outcome.normalizedCategoryID
        brand = outcome.brand ?? ""
        barcode = outcome.barcode
        scannedProduct = ProductLookupResult(
            genericName: outcome.genericName,
            normalizedCategoryID: outcome.normalizedCategoryID,
            brand: outcome.brand,
            packageAmountText: outcome.packageAmountText,
            thumbnailURLString: nil,
            source: outcome.source
        )
        dateMode = .reviewLater
        manualDate = Date()
        manualKind = .useBy
        if case .manual(let date, let kind)? = outcome.dateChoice {
            dateMode = .manual
            manualDate = date
            manualKind = kind
        }
    }

    /// Recent foods represent a new manual product, not a barcode correction.
    mutating func applyRecent(_ suggestion: RecentFoodSuggestion) {
        genericName = suggestion.genericName
        categoryID = suggestion.categoryID
        brand = ""
        barcode = nil
        scannedProduct = nil
        resetQuantity()
        dateMode = .reviewLater
        manualDate = Date()
        manualKind = .useBy
    }

    private mutating func resetQuantity() {
        hasQuantity = false
        quantityKind = .count
        quantityValue = ""
        quantityUnit = ""
    }
}

/// Manual food entry: required generic type, optional brand and quantity,
/// storage unit + compartment (or unassigned), and either a manual date or a
/// review-needed state. Fully offline (PRD-ADD-001..004, PRD-QTY-001..003).
/// Accepts a scanned outcome from the Implementation 5 flow to prefill.
struct AddItemView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.appEnvironment) private var environment

    @Query(sort: \StorageUnitRecord.sortIndex) private var units: [StorageUnitRecord]

    @State private var draft = AddItemDraft()
    @State private var recentSuggestions: [RecentFoodSuggestion] = []
    @State private var errorMessage: String?
    @State private var isPresentingUnitEditor = false
    @State private var isPresentingScanner = false
    @State private var nameErrorHidden = true
    @State private var didSave = false

    private let grocerySessionID: UUID?
    private let requireExplicitDestination: Bool
    private let recentDestinations: [GroceryDestination]
    private let onSaved: ((FoodItemRecord) -> Void)?
    private let onCancel: (() -> Void)?

    init(
        initialOutcome: ScanOutcome? = nil,
        initialDestination: GroceryDestination? = nil,
        requireExplicitDestination: Bool = false,
        grocerySessionID: UUID? = nil,
        recentDestinations: [GroceryDestination] = [],
        onSaved: ((FoodItemRecord) -> Void)? = nil,
        onCancel: (() -> Void)? = nil
    ) {
        self.grocerySessionID = grocerySessionID
        self.requireExplicitDestination = requireExplicitDestination
        self.recentDestinations = recentDestinations
        self.onSaved = onSaved
        self.onCancel = onCancel
        var initialDraft = initialOutcome.map(AddItemDraft.from) ?? AddItemDraft()
        initialDraft.selectedUnitID = initialDestination?.unitID
        initialDraft.selectedCompartmentID = initialDestination?.compartmentID
        _draft = State(initialValue: initialDraft)
    }

    var body: some View {
        NavigationStack {
            Form {
                scanSection
                foodSection
                detailsSection
                storageSection
                dateSection
            }
            .navigationTitle("Add item")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { if let onCancel { onCancel() } else { dismiss() } }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") { save() }
                        .disabled(didSave)
                        .font(UseTypography.button)
                        .accessibilityIdentifier("save-item-button")
                }
            }
            .alert("Could not add item", isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) { errorMessage = nil }
            } message: {
                Text(errorMessage ?? "")
            }
            .sheet(isPresented: $isPresentingUnitEditor) {
                UnitEditorView(unit: nil)
            }
            .sheet(isPresented: $isPresentingScanner) {
                ScanFlowView(
                    onComplete: { outcome in
                        applyScanOutcome(outcome)
                        isPresentingScanner = false
                    },
                    onManualEntry: { isPresentingScanner = false },
                    onCancel: { isPresentingScanner = false }
                )
            }
            .task {
                recentSuggestions = environment?.recentFoods.suggestions(context: modelContext, limit: 8) ?? []
                reconcileDestination()
            }
            .onChange(of: units.map(\.id)) { _, _ in
                reconcileDestination()
            }
            .onChange(of: availableCompartments.map(\.id)) { _, _ in
                reconcileDestination()
            }
        }
    }

    // MARK: Sections

    private var scanSection: some View {
        Section {
            Button {
                isPresentingScanner = true
            } label: {
                HStack(spacing: UseSpacing.base) {
                    Image(systemName: "barcode.viewfinder")
                        .font(.system(size: 20))
                    Text("Scan barcode or date")
                        .font(UseTypography.button)
                        .foregroundStyle(UseColor.textPrimary)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(UseColor.textSecondary)
                }
                .frame(minHeight: UseMetrics.minimumTarget)
            }
            .accessibilityIdentifier("scan-entry-button")
        }
    }

    private var foodSection: some View {
        Section {
            TextField("What is it?", text: $draft.genericName)
                .accessibilityIdentifier("food-name-field")

            if !nameErrorHidden {
                Text("A name is required.")
                    .font(UseTypography.supporting)
                    .foregroundStyle(UseColor.pastRecommendation)
            }

            Group {
                if !recentSuggestions.isEmpty {
                    Text("Recent")
                        .font(UseTypography.sectionTitle)
                        .accessibilityAddTraits(.isHeader)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: UseSpacing.base) {
                            ForEach(recentSuggestions) { suggestion in
                                Button {
                                    apply(suggestion)
                                } label: {
                                    Text(suggestion.genericName)
                                        .font(UseTypography.body)
                                        .padding(.horizontal, UseSpacing.gutter)
                                        .padding(.vertical, UseSpacing.base)
                                        .background(UseColor.freshTint, in: Capsule())
                                }
                                .frame(minHeight: UseMetrics.minimumTarget)
                                .accessibilityLabel("Add \(suggestion.genericName)")
                            }
                        }
                    }
                    .listRowInsets(EdgeInsets())
                }

                VStack(alignment: .leading, spacing: UseSpacing.cardSpacing) {
                    Text("Category")
                        .font(UseTypography.supporting)
                        .foregroundStyle(UseColor.textSecondary)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: UseSpacing.base) {
                            ForEach(FoodCatalog.categories) { category in
                                let isSelected = draft.categoryID == category.id
                                Button {
                                    draft.categoryID = category.id
                                    if draft.genericName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                        draft.genericName = category.title
                                    }
                                } label: {
                                    Label(category.title, systemImage: category.systemImage)
                                        .font(UseTypography.body)
                                        .padding(.horizontal, UseSpacing.gutter)
                                        .padding(.vertical, UseSpacing.base)
                                        .background(
                                            isSelected ? UseColor.ctaBlack : UseColor.surface,
                                            in: Capsule()
                                        )
                                        .foregroundStyle(isSelected ? Color.white : UseColor.textPrimary)
                                }
                                .frame(minHeight: UseMetrics.minimumTarget)
                                .accessibilityAddTraits(isSelected ? [.isSelected] : [])
                            }
                        }
                    }
                }
                .listRowInsets(EdgeInsets())
            }
        } header: {
            Text("Food")
        }
    }

    private var detailsSection: some View {
        Section("Details (optional)") {
            TextField("Brand", text: $draft.brand)
                .accessibilityIdentifier("brand-field")

            Toggle("Add quantity", isOn: $draft.hasQuantity)
                .accessibilityIdentifier("quantity-toggle")

            if draft.hasQuantity {
                Picker("Quantity type", selection: $draft.quantityKind) {
                    ForEach(QuantityKind.allCases, id: \.self) { kind in
                        Text(kind.title).tag(kind)
                    }
                }
                .pickerStyle(.segmented)
                .accessibilityLabel("Quantity type")

                HStack {
                    TextField("Amount", text: $draft.quantityValue)
                        .keyboardType(.decimalPad)
                        .accessibilityIdentifier("quantity-value-field")
                    TextField("Unit", text: $draft.quantityUnit, prompt: Text("e.g. g, ml, pieces"))
                        .accessibilityIdentifier("quantity-unit-field")
                }
                Label("Leave the amount blank to keep quantity unknown.", systemImage: "info.circle")
                    .font(UseTypography.supporting)
                    .foregroundStyle(UseColor.textSecondary)
            }
        }
    }

    private var storageSection: some View {
        Section("Storage") {
            if units.isEmpty {
                ContentUnavailableView {
                    Label("No storage unit", systemImage: "refrigerator")
                } description: {
                    Text("Create a fridge or freezer first.")
                } actions: {
                    Button("Add fridge or freezer") {
                        isPresentingUnitEditor = true
                    }
                    .accessibilityIdentifier("add-unit-from-item")
                }
            } else {
                ForEach(recentDestinations) { destination in
                    if let name = destinationLabel(destination) {
                        Button {
                            draft.selectedUnitID = destination.unitID
                            draft.selectedCompartmentID = destination.compartmentID
                        } label: {
                            Label(name, systemImage: "clock")
                        }
                        .frame(minHeight: UseMetrics.minimumTarget)
                        .accessibilityLabel("Recent destination: \(name)")
                    }
                }
                if requireExplicitDestination && draft.selectedUnitID == nil {
                    Text("Choose where to store this item before saving.")
                        .font(UseTypography.supporting)
                }
                Picker("Storage unit", selection: unitSelection) {
                    if requireExplicitDestination {
                        Text("Choose storage").tag(UUID?.none)
                    }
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
        }
    }

    private var dateSection: some View {
        Section("When should it be noticed?") {
            Picker("Date", selection: $draft.dateMode) {
                ForEach(AddItemDraft.DateMode.allCases) { mode in
                    Text(mode.title).tag(mode)
                }
            }
            .pickerStyle(.menu)
            .accessibilityLabel("Date handling")

            if draft.dateMode == .manual {
                DatePicker("Date", selection: $draft.manualDate, displayedComponents: .date)
                Picker("Kind", selection: $draft.manualKind) {
                    Text("Use by").tag(PrintedDateKind.useBy)
                    Text("Best before").tag(PrintedDateKind.bestBefore)
                    Text("Unknown printed date").tag(PrintedDateKind.unknown)
                }
            } else {
                Text("The item will be shown as needing review until you confirm a date.")
                    .font(UseTypography.supporting)
                    .foregroundStyle(UseColor.textSecondary)
            }
        }
    }

    // MARK: Helpers

    private func reconcileDestination() {
        guard requireExplicitDestination else {
            if draft.selectedUnitID == nil, let first = units.first { draft.selectedUnitID = first.id }
            return
        }
        // Quick route target may disappear between scene dispatch and save.
        // Never silently substitute the first available unit or a new zone.
        if let id = draft.selectedUnitID, !units.contains(where: { $0.id == id }) {
            draft.selectedUnitID = nil
            draft.selectedCompartmentID = nil
        }
        if let id = draft.selectedCompartmentID, !availableCompartments.contains(where: { $0.id == id }) {
            draft.selectedUnitID = nil
            draft.selectedCompartmentID = nil
        }
    }

    private var unitSelection: Binding<UUID?> {
        Binding(
            get: { draft.selectedUnitID },
            set: { id in
                guard draft.selectedUnitID != id else { return }
                draft.selectedUnitID = id
                draft.selectedCompartmentID = nil
            }
        )
    }

    private func destinationLabel(_ destination: GroceryDestination) -> String? {
        guard let unit = units.first(where: { $0.id == destination.unitID }) else { return nil }
        if let compartmentID = destination.compartmentID {
            guard let compartment = unit.compartments.first(where: { $0.id == compartmentID }) else { return nil }
            return "\(unit.name) · \(compartment.name)"
        }
        return "\(unit.name) · Unassigned"
    }

    private var availableCompartments: [CompartmentRecord] {
        guard let unit = selectedUnit else { return [] }
        return unit.compartments.sorted { $0.sortIndex < $1.sortIndex }
    }

    private var selectedUnit: StorageUnitRecord? {
        units.first { $0.id == draft.selectedUnitID }
    }

    private func apply(_ suggestion: RecentFoodSuggestion) {
        draft.applyRecent(suggestion)
    }

    private func buildQuantity() throws -> ItemQuantity? {
        guard draft.hasQuantity else { return nil }
        return try ItemQuantity.make(
            kind: draft.quantityKind,
            valueText: draft.quantityValue,
            unit: draft.quantityUnit
        )
    }

    private func applyScanOutcome(_ outcome: ScanOutcome) {
        draft.applyScan(outcome)
    }

    private func save() {
        guard !didSave else { return }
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
            let quantity = try buildQuantity()
            let compartment = availableCompartments.first { $0.id == draft.selectedCompartmentID }
            guard draft.selectedCompartmentID == nil || compartment != nil else {
                throw UseError.invalidSelection
            }
            let dateChoice: ItemDateChoice = draft.dateMode == .manual
                ? .manual(date: draft.manualDate, kind: draft.manualKind)
                : .reviewLater
            let item = try environment.foodRepository.addItem(
                genericName: draft.genericName,
                categoryID: draft.categoryID,
                brand: draft.brand.isEmpty ? nil : draft.brand,
                storageUnit: selectedUnit,
                compartment: compartment,
                quantity: quantity,
                dateChoice: dateChoice,
                barcode: draft.barcode,
                addedAt: environment.clock.now(),
                grocerySessionID: grocerySessionID
            )
            didSave = true
            writeBarcodeCache()
            if let onSaved { onSaved(item) } else { dismiss() }
        } catch {
            errorMessage = (error as? UseError)?.errorDescription ?? error.localizedDescription
        }
    }

    /// PRD-BAR-004: user corrections and confirmed lookups are cached locally
    /// for the scanned barcode. Provider values that were used unchanged are
    /// cached as provider entries; anything the user edited or classified is
    /// cached as a user correction that outranks later remote responses.
    private func writeBarcodeCache() {
        guard let environment, let barcode = draft.barcode else { return }
        let name = draft.genericName.trimmingCharacters(in: .whitespacesAndNewlines)
        let brand = draft.brand.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? nil
            : draft.brand.trimmingCharacters(in: .whitespacesAndNewlines)

        if let scanned = draft.scannedProduct,
           scanned.source != .user,
           scanned.genericName == name,
           scanned.normalizedCategoryID == draft.categoryID,
           scanned.brand == brand {
            environment.barcodeCache.upsert(
                lookup: scanned,
                barcode: barcode,
                lastFetchedAt: environment.clock.now()
            )
        } else {
            environment.barcodeCache.upsertUserCorrection(
                barcode: barcode,
                genericName: name,
                categoryID: draft.categoryID,
                brand: brand,
                packageAmountText: draft.scannedProduct?.packageAmountText
            )
        }
    }
}

extension QuantityKind {
    var title: String {
        switch self {
        case .count: "Count"
        case .mass: "Mass"
        case .volume: "Volume"
        case .fraction: "Fraction"
        }
    }
}

#Preview {
    AddItemView()
        .environment(\.appEnvironment, AppEnvironment.preview())
        .modelContainer(PreviewStore.previewContainer)
}