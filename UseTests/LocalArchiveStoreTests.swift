import Foundation
import SwiftData
import Testing
@testable import Use

/// Native SwiftData tests; not part of the portable codec gate.
@MainActor
struct LocalArchiveStoreTests {
    private struct InjectedFailure: Error {}

    @Test func previewCancelAndRoundTripPreserveRecordsAndCache() throws {
        let container = try ModelContainerFactory.make(inMemory: true)
        let context = container.mainContext
        let cache = BarcodeCacheEntryRecord(barcode: "123", genericName: "Existing correction",
                                            isUserCorrected: true)
        context.insert(cache)
        try context.save()
        var saves = 0
        let store = LocalArchiveStore(container: container, commit: { context in
            saves += 1
            try context.save()
        })
        let archive = LocalArchiveCodecTests.fixture()
        let preview = try LocalArchiveCodec.preview(LocalArchiveCodec.encode(archive))
        #expect(try store.canRestoreIntoCurrentStore())
        #expect(try store.restore(preview, decision: .cancel) == nil)
        #expect(saves == 0)
        #expect(try context.fetchCount(FetchDescriptor<FoodItemRecord>()) == 0)

        #expect(try store.restore(preview, decision: .restoreIntoEmptyStore) == preview.summary)
        #expect(saves == 1)
        let exported = try LocalArchiveCodec.preview(store.export(includeHistory: true, now: archive.exportedAt))
        #expect(exported.archive == archive)
        #expect(try context.fetch(FetchDescriptor<BarcodeCacheEntryRecord>()).first?.genericName == "Existing correction")
        let current = try context.fetch(FetchDescriptor<FoodItemRecord>())
        #expect(current.first?.storageUnit?.id == archive.units.first?.id)
        #expect(current.first?.compartment?.id == archive.compartments.first?.id)
        #expect(!context.hasChanges)
        let noHistory = try LocalArchiveCodec.preview(store.export(includeHistory: false, now: archive.exportedAt))
        #expect(noHistory.archive.history == nil)
        #expect(noHistory.archive.activeItems == archive.activeItems)
        #expect(try context.fetchCount(FetchDescriptor<FoodHistoryEventRecord>()) == 1)
        #expect(!((try? store.canRestoreIntoCurrentStore()) ?? true))
    }

    @Test func targetChangeAfterPreviewRefusesRestoreWithoutTouchingExistingRecord() throws {
        let container = try ModelContainerFactory.make(inMemory: true)
        let context = container.mainContext
        let store = LocalArchiveStore(container: container)
        let preview = try LocalArchiveCodec.preview(LocalArchiveCodec.encode(LocalArchiveCodecTests.fixture()))
        #expect(try store.canRestoreIntoCurrentStore())
        let existing = StorageUnitRecord(name: "Keep me", kind: .fridge)
        context.insert(existing)
        try context.save()
        #expect(throws: LocalArchiveError.targetNotEmpty) {
            try store.restore(preview, decision: .restoreIntoEmptyStore)
        }
        #expect(try context.fetch(FetchDescriptor<StorageUnitRecord>()).map(\.id) == [existing.id])
        #expect(try context.fetchCount(FetchDescriptor<FoodItemRecord>()) == 0)
    }

    @Test func writeFailureRollsBackAllInsertedRowsAndPreservesCache() throws {
        let container = try ModelContainerFactory.make(inMemory: true)
        let context = container.mainContext
        context.insert(BarcodeCacheEntryRecord(barcode: "123", genericName: "Keep"))
        try context.save()
        let preview = try LocalArchiveCodec.preview(LocalArchiveCodec.encode(LocalArchiveCodecTests.fixture()))
        let store = LocalArchiveStore(container: container, commit: { _ in throw InjectedFailure() })
        #expect(throws: LocalArchiveError.writeFailed) {
            try store.restore(preview, decision: .restoreIntoEmptyStore)
        }
        let fresh = ModelContext(container)
        for candidate in [context, fresh] {
            #expect(try candidate.fetchCount(FetchDescriptor<StorageUnitRecord>()) == 0)
            #expect(try candidate.fetchCount(FetchDescriptor<CompartmentRecord>()) == 0)
            #expect(try candidate.fetchCount(FetchDescriptor<FoodItemRecord>()) == 0)
            #expect(try candidate.fetchCount(FetchDescriptor<FoodHistoryEventRecord>()) == 0)
            #expect(try candidate.fetchCount(FetchDescriptor<BarcodeCacheEntryRecord>()) == 1)
        }
        #expect(!context.hasChanges)
    }

    @Test func pendingEditsAreNotRolledBackByRestore() throws {
        let container = try ModelContainerFactory.make(inMemory: true)
        let context = container.mainContext
        context.autosaveEnabled = false
        let store = LocalArchiveStore(container: container)
        let pending = BarcodeCacheEntryRecord(barcode: "456", genericName: "Pending")
        context.insert(pending)
        let preview = try LocalArchiveCodec.preview(LocalArchiveCodec.encode(LocalArchiveCodecTests.fixture()))
        #expect(throws: LocalArchiveError.unsavedChanges) {
            try store.restore(preview, decision: .restoreIntoEmptyStore)
        }
        #expect(context.hasChanges)
        try context.save()
        #expect(try context.fetchCount(FetchDescriptor<BarcodeCacheEntryRecord>()) == 1)
    }
}
