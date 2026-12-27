import SwiftData
import SwiftUI

/// A session is an explicit sequence of ordinary confirmed AddItem drafts.
/// The scanner never writes a record; each Save uses the same repository and
/// cache path as the normal Add Item sheet.
struct GroceryFlowView: View {
    private enum Stage {
        case ready
        case scan(UUID)
        case draft(UUID, ScanOutcome?)
    }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.appEnvironment) private var environment
    @Query(sort: \StorageUnitRecord.sortIndex) private var units: [StorageUnitRecord]

    @State private var sessionID = UUID()
    @State private var stage: Stage = .ready
    @State private var session = GrocerySession()
    @State private var recents = GroceryRecentDestinations()
    @State private var confirmUndo = false
    @State private var errorMessage: String?

    var body: some View {
        Group {
            switch stage {
            case .ready:
                readyScreen
            case .scan(let id):
                ScanFlowView(
                    onComplete: { outcome in
                        guard isCurrentScan(id) else { return }
                        stage = .draft(UUID(), outcome)
                    },
                    onManualEntry: {
                        guard isCurrentScan(id) else { return }
                        stage = .draft(UUID(), nil)
                    },
                    onCancel: {
                        guard isCurrentScan(id) else { return }
                        stage = .ready
                    }
                )
                .id(id)
            case .draft(let id, let outcome):
                AddItemView(
                    initialOutcome: outcome,
                    initialDestination: validRecents.first,
                    grocerySessionID: sessionID,
                    recentDestinations: validRecents,
                    onSaved: { item in
                        guard isCurrentDraft(id) else { return }
                        committed(item)
                    },
                    onCancel: {
                        guard isCurrentDraft(id) else { return }
                        stage = .ready
                    }
                )
                .id(id)
            }
        }
        .interactiveDismissDisabled(true)
        .task {
            recents = GroceryRecentDestinations(data: environment?.defaults.data(forKey: GroceryRecentDestinations.defaultsKey))
        }
        .confirmationDialog("Undo last add?", isPresented: $confirmUndo, titleVisibility: .visible) {
            if let receipt = session.lastAdd {
                Button("Undo \(receipt.name)", role: .destructive) {
                    undo(receipt)
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Only the last item added in this session is removed, if it is unchanged. Removal history is not changed.")
        }
        .alert("Grocery session", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private var readyScreen: some View {
        NavigationStack {
            List {
                Section {
                    Label("\(session.addedCount) added", systemImage: "checkmark.circle")
                        .font(UseTypography.sectionTitle)
                        .accessibilityIdentifier("grocery-added-count")
                    Text("Scan or enter each item, check its destination and date, then save. Nothing is added until you confirm.")
                        .font(UseTypography.supporting)
                        .foregroundStyle(UseColor.textSecondary)
                }
                Section {
                    Button {
                        stage = .scan(UUID())
                    } label: {
                        Label(session.addedCount == 0 ? "Scan first item" : "Scan next item", systemImage: "barcode.viewfinder")
                    }
                    .frame(minHeight: UseMetrics.minimumTarget)
                    .accessibilityIdentifier("grocery-scan-next")
                    Button {
                        stage = .draft(UUID(), nil)
                    } label: {
                        Label("Add manually", systemImage: "plus")
                    }
                    .frame(minHeight: UseMetrics.minimumTarget)
                    .accessibilityIdentifier("grocery-add-manual")
                }
                if let receipt = session.lastAdd {
                    Section {
                        Button {
                            confirmUndo = true
                        } label: {
                            Label("Undo last add: \(receipt.name)", systemImage: "arrow.uturn.backward")
                        }
                        .frame(minHeight: UseMetrics.minimumTarget)
                        .accessibilityIdentifier("grocery-undo-last")
                    }
                }
            }
            .navigationTitle("Unload groceries")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") {
                        environment?.foodRepository.finishGrocerySession(sessionID)
                        dismiss()
                    }
                        .accessibilityIdentifier("grocery-done")
                }
            }
        }
    }

    private var validRecents: [GroceryDestination] {
        let available = units.flatMap { unit in
            [GroceryDestination(unitID: unit.id, compartmentID: nil)] + unit.compartments.map {
                GroceryDestination(unitID: unit.id, compartmentID: $0.id)
            }
        }
        return recents.valid(among: Set(available))
    }

    private func isCurrentScan(_ id: UUID) -> Bool {
        if case .scan(let active) = stage { return active == id }
        return false
    }

    private func isCurrentDraft(_ id: UUID) -> Bool {
        if case .draft(let active, _) = stage { return active == id }
        return false
    }

    private func committed(_ item: FoodItemRecord) {
        let receipt = GroceryAddReceipt(record: item)
        guard session.recordCommittedAdd(itemID: item.id, receipt: receipt) else { return }
        if let receipt {
            recents.recordCommitted(receipt.destination)
            do {
                let data = try recents.encoded()
                environment?.defaults.set(data, forKey: GroceryRecentDestinations.defaultsKey)
            } catch {
                errorMessage = "The item was saved, but the recent destination could not be saved."
            }
        } else {
            errorMessage = "The item was saved, but the last-add undo is unavailable."
        }
        stage = .ready
    }

    private func undo(_ receipt: GroceryAddReceipt) {
        guard session.lastAdd == receipt, let environment else { return }
        do {
            try environment.foodRepository.undoGroceryAdd(receipt, sessionID: sessionID)
            session.recordCommittedUndo(receipt)
        } catch {
            if let error = error as? UseError, error == .undoUnavailable {
                errorMessage = "That item has changed or is no longer available. Nothing was undone."
            } else {
                errorMessage = error.localizedDescription
            }
        }
    }
}
