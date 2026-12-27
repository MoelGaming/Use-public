//
//  ZonePickerSheet.swift
//  Use
//
//  Created by Use project contributors on 05/08/2026.
//

import SwiftData
import SwiftUI

/// PRD-MAP-004: accessible move without drag. Presents every zone in the unit
/// (plus Unassigned) as plain buttons so VoiceOver and keyboard users can move
/// an item, and so UI tests have a deterministic path.
struct ZonePickerSheet: View {
    let item: FoodItemRecord
    let unit: StorageUnitRecord

    @Environment(\.dismiss) private var dismiss
    @Environment(\.appEnvironment) private var environment

    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(zoneChoices, id: \.target) { choice in
                        Button {
                            move(to: choice.target)
                        } label: {
                            HStack {
                                Image(systemName: choice.systemImage)
                                    .font(.system(size: 16, weight: .medium))
                                    .foregroundStyle(UseColor.fresh)
                                    .frame(width: 32, height: 32)
                                    .background(UseColor.freshTint, in: RoundedRectangle(cornerRadius: 10))
                                Text(choice.name)
                                    .font(UseTypography.body)
                                    .foregroundStyle(UseColor.textPrimary)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                if choice.target == currentTarget {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 14, weight: .bold))
                                        .foregroundStyle(UseColor.fresh)
                                }
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("move-to-zone-\(choice.identifier)")
                        .accessibilityAddTraits(choice.target == currentTarget ? [.isSelected] : [])
                    }
                } header: {
                    Text("Zones in \(unit.name)")
                } footer: {
                    Text("Moves \"\(item.genericName)\" into the selected zone.")
                }
            }
            .navigationTitle("Move item")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                }
            }
            .alert("Could not move item", isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) { errorMessage = nil }
            } message: {
                Text(errorMessage ?? "")
            }
        }
    }

    private struct ZoneChoice: Identifiable, Equatable {
        let target: StorageZoneTarget
        let name: String
        let systemImage: String

        var id: StorageZoneTarget { target }
        var identifier: String {
            name.lowercased().replacingOccurrences(of: " ", with: "-")
        }
    }

    private var zoneChoices: [ZoneChoice] {
        var choices = unit.compartments.sorted { $0.sortIndex < $1.sortIndex }.map { compartment in
            ZoneChoice(
                target: .compartment(compartment.id),
                name: compartment.name,
                systemImage: compartmentSymbol(for: compartment.kind)
            )
        }
        choices.append(ZoneChoice(
            target: .unassigned,
            name: "Unassigned",
            systemImage: "square.dashed"
        ))
        return choices
    }

    private var currentTarget: StorageZoneTarget {
        item.compartment.map { .compartment($0.id) } ?? .unassigned
    }

    private func compartmentSymbol(for kind: CompartmentKind) -> String {
        switch kind {
        case .shelf: "square.stack.3d.up"
        case .drawer: "tray"
        case .doorShelf: "door.left.hand.open"
        case .freezerDrawer: "snowflake"
        case .custom: "square.dashed"
        }
    }

    private func move(to target: StorageZoneTarget) {
        guard let environment else { return }
        let compartment: CompartmentRecord?
        switch target {
        case .unassigned:
            compartment = nil
        case .compartment(let id):
            compartment = unit.compartments.first { $0.id == id }
        }
        do {
            try environment.storageRepository.moveItem(item, to: compartment)
            environment.hapticFeedback.dropAccepted()
            dismiss()
        } catch {
            environment.hapticFeedback.dropRejected()
            errorMessage = (error as? UseError)?.errorDescription ?? error.localizedDescription
        }
    }
}

#Preview {
    let container = PreviewStore.previewContainer
    let context = container.mainContext
    let unit = try! context.fetch(FetchDescriptor<StorageUnitRecord>(sortBy: [SortDescriptor(\.sortIndex)])).first!
    let item = unit.items.first!
    return ZonePickerSheet(item: item, unit: unit)
        .environment(\.appEnvironment, AppEnvironment.preview())
        .modelContainer(container)
}