//
//  RemovalUndoCenter.swift
//  Use
//
//  Created by Use project contributors on 05/08/2026.
//

import Foundation
import Observation

/// In-memory state for the transient removal-undo banner. The undo token is
/// already durable on the history record, so the banner is only the UI affordance
/// (PRD-REM-004). See `docs/DATA_MODEL.md` section 7.
@Observable
@MainActor
final class RemovalUndoCenter {
    struct Entry: Identifiable, Equatable {
        let undoToken: UUID
        let name: String
        let removedAt: Date

        var id: UUID { undoToken }
    }

    private(set) var entry: Entry?
    private var clearTask: Task<Void, Never>?

    func record(undoToken: UUID, name: String) {
        entry = Entry(undoToken: undoToken, name: name, removedAt: Date())
        clearTask?.cancel()
        clearTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(10))
            guard !Task.isCancelled else { return }
            self?.clear()
        }
    }

    func clear() {
        clearTask?.cancel()
        clearTask = nil
        entry = nil
    }
}