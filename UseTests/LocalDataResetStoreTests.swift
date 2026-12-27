import Foundation
import SwiftData
import Testing
@testable import Use

@MainActor
struct LocalDataResetStoreTests {
    private struct Failure: Error {}

    @Test func explicitConfirmationAndRollback() throws {
        let container = try ModelContainerFactory.make(inMemory: true)
        let context = container.mainContext
        let archive = LocalArchiveCodecTests.fixture()
        let preview = try LocalArchiveCodec.preview(LocalArchiveCodec.encode(archive))
        try LocalArchiveStore(container: container).restore(preview, decision: .restoreIntoEmptyStore)
        context.insert(BarcodeCacheEntryRecord(barcode: "123", genericName: "Keep on failure"))
        try context.save()
        var saves = 0
        let failing = LocalDataResetStore(container: container, commit: { _ in
            saves += 1
            throw Failure()
        })
        #expect(try !failing.reset(confirmation: "delete"))
        #expect(saves == 0)
        #expect(throws: LocalArchiveError.writeFailed) {
            try failing.reset(confirmation: "DELETE")
        }
        #expect(saves == 1)
        let fresh = ModelContext(container)
        #expect(try fresh.fetchCount(FetchDescriptor<FoodItemRecord>()) == archive.activeItems.count)
        #expect(try fresh.fetchCount(FetchDescriptor<StorageUnitRecord>()) == archive.units.count)
        #expect(try fresh.fetchCount(FetchDescriptor<FoodHistoryEventRecord>()) == (archive.history?.count ?? 0))
        #expect(try fresh.fetchCount(FetchDescriptor<BarcodeCacheEntryRecord>()) == 1)

        let successful = LocalDataResetStore(container: container)
        #expect(try successful.reset(confirmation: "DELETE"))
        let emptied = ModelContext(container)
        #expect(try emptied.fetchCount(FetchDescriptor<FoodItemRecord>()) == 0)
        #expect(try emptied.fetchCount(FetchDescriptor<StorageUnitRecord>()) == 0)
        #expect(try emptied.fetchCount(FetchDescriptor<CompartmentRecord>()) == 0)
        #expect(try emptied.fetchCount(FetchDescriptor<FoodHistoryEventRecord>()) == 0)
        #expect(try emptied.fetchCount(FetchDescriptor<BarcodeCacheEntryRecord>()) == 0)
    }
}
