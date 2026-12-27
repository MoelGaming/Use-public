//
//  EditLayoutView.swift
//  Use
//
//  Created by Use project contributors on 05/08/2026.
//

import SwiftData
import SwiftUI

/// A zone being edited in the free-form canvas.
struct EditLayoutCell: Identifiable {
    let id: UUID
    let name: String
    let kind: CompartmentKind
    var rect: CompartmentRect
}

/// PRD-STO-003: layout editing is a distinct mode from item movement. The
/// canvas shows normalized zone rectangles; zones are dragged to reposition
/// and resized with the corner handle. Everything snaps to a grid and stays
/// inside the canvas; invalid layouts cannot be saved (PRD-STO-004).
struct EditLayoutView: View {
    let unitID: UUID

    @Environment(\.dismiss) private var dismiss
    @Environment(\.appEnvironment) private var environment

    @Query private var units: [StorageUnitRecord]

    @State private var cells: [EditLayoutCell] = []
    @State private var dragAnchor: CompartmentRect?
    @State private var resizeAnchor: CompartmentRect?
    @State private var errorMessage: String?

    init(unitID: UUID) {
        self.unitID = unitID
        let targetID = unitID
        _units = Query(filter: #Predicate<StorageUnitRecord> { $0.id == targetID })
    }

    private var unit: StorageUnitRecord? { units.first }

    var body: some View {
        NavigationStack {
            Group {
                if let unit {
                    content(for: unit)
                } else {
                    ContentUnavailableView {
                        Label("Storage unit not found", systemImage: "refrigerator")
                    } description: {
                        Text("This storage unit no longer exists.")
                    }
                }
            }
            .navigationTitle("Edit layout")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") { save() }
                        .font(UseTypography.button)
                        .accessibilityIdentifier("save-layout-button")
                }
            }
            .alert("Could not save layout", isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) { errorMessage = nil }
            } message: {
                Text(errorMessage ?? "")
            }
        }
        .task {
            loadCells()
        }
    }

    private func content(for unit: StorageUnitRecord) -> some View {
        VStack(alignment: .leading, spacing: UseSpacing.gutter) {
            Text("Drag zones to reposition. Use the corner handle to resize. Zones snap to the grid and always stay inside the canvas.")
                .font(UseTypography.supporting)
                .foregroundStyle(UseColor.textSecondary)
                .padding(.horizontal, UseSpacing.gutter)

            canvas(for: unit)

            Text("Add or remove zones from the Zones list on the unit screen.")
                .font(UseTypography.supporting)
                .foregroundStyle(UseColor.textSecondary)
                .padding(.horizontal, UseSpacing.gutter)

            Spacer()
        }
        .padding(.top, UseSpacing.base)
    }

    // MARK: Canvas

    private func canvas(for unit: StorageUnitRecord) -> some View {
        GeometryReader { geo in
            ZStack {
                RoundedRectangle(cornerRadius: UseMetrics.largeCardRadius)
                    .fill(UseColor.surface)
                    .overlay(
                        RoundedRectangle(cornerRadius: UseMetrics.largeCardRadius)
                            .stroke(UseColor.textPrimary.opacity(0.1), lineWidth: 1)
                    )

                ForEach($cells) { $cell in
                    LayoutCellView(name: cell.name, kind: cell.kind)
                        .frame(
                            width: max(cell.rect.width * geo.size.width, 24),
                            height: max(cell.rect.height * geo.size.height, 24)
                        )
                        .position(
                            x: (cell.rect.x + cell.rect.width / 2) * geo.size.width,
                            y: (cell.rect.y + cell.rect.height / 2) * geo.size.height
                        )
                        .gesture(panGesture(for: cell.id, canvasSize: geo.size))
                        .overlay(alignment: .bottomTrailing) {
                            resizeHandle(for: cell.id, canvasSize: geo.size)
                        }
                }
            }
            .contentShape(Rectangle())
        }
        .aspectRatio(0.72, contentMode: .fit)
        .padding(.horizontal, UseSpacing.gutter)
        .accessibilityLabel("\(unit.compartments.count) zones in the layout")
    }

    private func panGesture(for cellID: UUID, canvasSize: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 1)
            .onChanged { value in
                guard let index = cells.firstIndex(where: { $0.id == cellID }) else { return }
                if dragAnchor == nil { dragAnchor = cells[index].rect }
                guard let anchor = dragAnchor else { return }
                var rect = anchor
                rect.x += value.translation.width / canvasSize.width
                rect.y += value.translation.height / canvasSize.height
                cells[index].rect = LayoutTemplates.clamped(rect)
            }
            .onEnded { value in
                guard let index = cells.firstIndex(where: { $0.id == cellID }) else {
                    dragAnchor = nil
                    return
                }
                if dragAnchor == nil { dragAnchor = cells[index].rect }
                guard let anchor = dragAnchor else { return }
                var rect = anchor
                rect.x += value.translation.width / canvasSize.width
                rect.y += value.translation.height / canvasSize.height
                cells[index].rect = LayoutTemplates.snapped(rect)
                dragAnchor = nil
            }
    }

    private func resizeHandle(for cellID: UUID, canvasSize: CGSize) -> some View {
        Image(systemName: "arrow.up.left.and.arrow.down.right")
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(UseColor.fresh)
            .frame(width: 26, height: 26)
            .background(UseColor.surface, in: Circle())
            .overlay(Circle().stroke(UseColor.fresh.opacity(0.5), lineWidth: 1))
            .padding(4)
            .contentShape(Circle())
            .accessibilityLabel("Resize \(name(for: cellID))")
            .gesture(
                DragGesture(minimumDistance: 1)
                    .onChanged { value in
                        guard let index = cells.firstIndex(where: { $0.id == cellID }) else { return }
                        if resizeAnchor == nil { resizeAnchor = cells[index].rect }
                        guard let anchor = resizeAnchor else { return }
                        var rect = anchor
                        rect.width = anchor.width + value.translation.width / canvasSize.width
                        rect.height = anchor.height + value.translation.height / canvasSize.height
                        cells[index].rect = LayoutTemplates.clamped(rect)
                    }
                    .onEnded { value in
                        guard let index = cells.firstIndex(where: { $0.id == cellID }) else {
                            resizeAnchor = nil
                            return
                        }
                        if resizeAnchor == nil { resizeAnchor = cells[index].rect }
                        guard let anchor = resizeAnchor else { return }
                        var rect = anchor
                        rect.width = anchor.width + value.translation.width / canvasSize.width
                        rect.height = anchor.height + value.translation.height / canvasSize.height
                        cells[index].rect = LayoutTemplates.snapped(rect)
                        resizeAnchor = nil
                    }
            )
    }

    // MARK: Data

    private func loadCells() {
        guard let unit else { return }
        cells = unit.compartments
            .sorted { $0.sortIndex < $1.sortIndex }
            .map { compartment in
                EditLayoutCell(
                    id: compartment.id,
                    name: compartment.name,
                    kind: compartment.kind,
                    rect: CompartmentRect(
                        x: compartment.normalizedX,
                        y: compartment.normalizedY,
                        width: compartment.normalizedWidth,
                        height: compartment.normalizedHeight
                    )
                )
            }
    }

    private func name(for cellID: UUID) -> String {
        cells.first { $0.id == cellID }?.name ?? "zone"
    }

    private func save() {
        guard let environment, let unit else { return }
        do {
            let rects = Dictionary(uniqueKeysWithValues: cells.map { ($0.id, $0.rect) })
            try environment.storageRepository.updateLayout(for: unit, rects: rects)
            environment.hapticFeedback.layoutSaved()
            dismiss()
        } catch {
            errorMessage = (error as? UseError)?.errorDescription ?? error.localizedDescription
        }
    }
}

/// One zone rectangle inside the layout canvas.
private struct LayoutCellView: View {
    let name: String
    let kind: CompartmentKind

    var body: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 10)
                .fill(UseColor.surface)
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(UseColor.fresh.opacity(0.7), lineWidth: 1.5)
                )

            VStack(alignment: .leading, spacing: 2) {
                Text(name)
                    .font(UseTypography.countdown)
                    .foregroundStyle(UseColor.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(kind.title)
                    .font(.system(size: 10))
                    .foregroundStyle(UseColor.textSecondary)
                    .lineLimit(1)
            }
            .padding(6)
        }
    }
}

extension CompartmentKind {
    /// Short user-facing kind title for the layout editor.
    var title: String {
        switch self {
        case .shelf: "Shelf"
        case .drawer: "Drawer"
        case .doorShelf: "Door shelf"
        case .freezerDrawer: "Freezer drawer"
        case .custom: "Custom"
        }
    }
}

#Preview {
    let container = PreviewStore.previewContainer
    let unit = try! container.mainContext.fetch(FetchDescriptor<StorageUnitRecord>(sortBy: [SortDescriptor(\.sortIndex)])).first!
    return EditLayoutView(unitID: unit.id)
        .environment(\.appEnvironment, AppEnvironment.preview())
        .modelContainer(container)
}