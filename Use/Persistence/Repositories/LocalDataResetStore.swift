import Foundation
import SwiftData

/// Deliberate user-only data reset. No caller can trigger a deletion without
/// the exact local confirmation string. Never delete the physical store file.
@MainActor
struct LocalDataResetStore {
    let container: ModelContainer
    private let commit: (ModelContext) throws -> Void

    init(container: ModelContainer, commit: @escaping (ModelContext) throws -> Void = { try $0.save() }) {
        self.container = container
        self.commit = commit
    }

    func reset(confirmation: String) throws -> Bool {
        guard confirmation == "DELETE" else { return false }
        let context = container.mainContext
        guard !context.hasChanges else { throw LocalArchiveError.unsavedChanges }

        // Capture every collection before any mutation; a failed fetch leaves
        // everything as-is. Delete active items first, then units (cascade
        // their managed zones), plus standalone orphan compartments.
        let items = try context.fetch(FetchDescriptor<FoodItemRecord>())
        let events = try context.fetch(FetchDescriptor<FoodHistoryEventRecord>())
        let units = try context.fetch(FetchDescriptor<StorageUnitRecord>())
        let zones = try context.fetch(FetchDescriptor<CompartmentRecord>())
        let unitIDs = Set(units.map(\.id))
        let orphans = zones.filter { zone in
            guard let parent = zone.storageUnit else { return true }
            return !unitIDs.contains(parent.id)
        }
        let cache = try context.fetch(FetchDescriptor<BarcodeCacheEntryRecord>())
        let autosave = context.autosaveEnabled
        context.autosaveEnabled = false
        defer { context.autosaveEnabled = autosave }
        do {
            for item in items { context.delete(item) }
            for event in events { context.delete(event) }
            for zone in orphans { context.delete(zone) }
            for unit in units { context.delete(unit) }
            for entry in cache { context.delete(entry) }
            try commit(context)
        } catch {
            context.rollback()
            throw LocalArchiveError.writeFailed
        }
        return true
    }
}
