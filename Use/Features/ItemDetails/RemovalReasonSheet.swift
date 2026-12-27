//
//  RemovalReasonSheet.swift
//  Use
//
//  Created by Use project contributors on 05/08/2026.
//

import SwiftData
import SwiftUI

/// Records why an item left inventory (PRD-REM-001). "Used" is the fastest,
/// default-first path (PRD-REM-002). Removal writes a durable history event
/// before the active record disappears (PRD-REM-003).
struct RemovalReasonSheet: View {
    let itemID: UUID

    @Environment(\.dismiss) private var dismiss
    @Environment(\.appEnvironment) private var environment
    @Environment(RemovalUndoCenter.self) private var undoCenter

    @Query private var items: [FoodItemRecord]

    @State private var isBusy = false
    @State private var errorMessage: String?

    init(itemID: UUID) {
        self.itemID = itemID
        let targetID = itemID
        _items = Query(filter: #Predicate<FoodItemRecord> { $0.id == targetID })
    }

    var body: some View {
        NavigationStack {
            Group {
                if let item = items.first {
                    List {
                        Section {
                            LabeledContent("Item") {
                                Text(item.genericName)
                            }
                            .accessibilityElement(children: .combine)
                        }

                        Section("Why was it removed?") {
                            ForEach(reasons) { reason in
                                Button {
                                    remove(item, reason: reason.kind)
                                } label: {
                                    HStack {
                                        Label(reason.title, systemImage: reason.systemImage)
                                            .foregroundStyle(UseColor.textPrimary)
                                        Spacer()
                                        if reason.isFastest {
                                            Text("Quickest")
                                                .font(UseTypography.countdown)
                                                .foregroundStyle(UseColor.fresh)
                                                .accessibilityLabel("Fastest option")
                                        }
                                    }
                                }
                                .accessibilityIdentifier("reason-\(reason.kind.rawValue)")
                            }
                        }
                    }
                    .disabled(isBusy)
                    .overlay {
                        if isBusy {
                            ProgressView()
                                .accessibilityLabel("Removing item")
                        }
                    }
                } else {
                    ContentUnavailableView {
                        Label("Item already removed", systemImage: "checkmark.circle")
                    } description: {
                        Text("Nothing to do here.")
                    }
                }
            }
            .navigationTitle("Remove item")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Cancel") { dismiss() }
                        .disabled(isBusy)
                }
            }
            .interactiveDismissDisabled(isBusy)
            .alert("Could not remove item", isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) { errorMessage = nil }
            } message: {
                Text(errorMessage ?? "")
            }
        }
    }

    private struct Reason: Identifiable {
        let kind: RemovalReason
        let title: String
        let systemImage: String
        let isFastest: Bool
        var id: RemovalReason { kind }
    }

    private let reasons: [Reason] = [
        Reason(kind: .used, title: "Used it up", systemImage: "checkmark", isFastest: true),
        Reason(kind: .thrownAway, title: "Threw it away", systemImage: "trash", isFastest: false),
        Reason(kind: .expired, title: "Went past its date", systemImage: "calendar.badge.exclamationmark", isFastest: false),
        Reason(kind: .donated, title: "Donated or gave away", systemImage: "heart", isFastest: false),
    ]

    private func remove(_ item: FoodItemRecord, reason: RemovalReason) {
        guard let environment else { return }
        isBusy = true
        do {
            let undoToken = try environment.foodRepository.removeItem(item, reason: reason)
            undoCenter.record(undoToken: undoToken, name: item.genericName)
            dismiss()
        } catch {
            errorMessage = (error as? UseError)?.errorDescription ?? error.localizedDescription
        }
        isBusy = false
    }
}

#Preview {
    let container = PreviewStore.previewContainer
    let item = try! container.mainContext.fetch(FetchDescriptor<FoodItemRecord>()).first!
    return RemovalReasonSheet(itemID: item.id)
        .environment(\.appEnvironment, AppEnvironment.preview())
        .environment(RemovalUndoCenter())
        .modelContainer(container)
}