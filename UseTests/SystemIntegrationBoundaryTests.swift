import Foundation
import Testing
@testable import Use

struct SystemIntegrationBoundaryTests {
    private let unitID = UUID(uuidString: "11111111-1111-1111-1111-111111111111")!
    private let zoneID = UUID(uuidString: "22222222-2222-2222-2222-222222222222")!
    private let itemID = UUID(uuidString: "33333333-3333-3333-3333-333333333333")!

    @Test func quickRoutesRoundTripOnlyTypedNavigation() {
        let routes: [UseQuickRoute] = [
            .scan, .manualAdd, .goingBad, .groceryMode, .item(itemID),
            .scanTo(unitID: unitID, compartmentID: nil),
            .scanTo(unitID: unitID, compartmentID: zoneID)
        ]
        for route in routes {
            #expect(UseQuickRoute(url: route.url) == route)
        }
    }

    @Test func untrustedURLsCannotRequestMutationOrUnrecognizedPayload() throws {
        let prefix = "\(UseQuickRoute.scheme)://quick/v1/"
        let rejected = [
            "https://quick/v1/scan",
            "\(UseQuickRoute.scheme)://evil/v1/scan",
            "\(UseQuickRoute.scheme)://user@quick/v1/scan",
            "\(UseQuickRoute.scheme)://quick:443/v1/scan",
            "\(UseQuickRoute.scheme)://quick/v2/scan",
            prefix + "scan?barcode=123",
            prefix + "scan?",
            prefix + "scan#",
            prefix + "scan/",
            prefix + "scan%2F",
            prefix + "manual/../scan",
            prefix + "delete/\(itemID)",
            prefix + "item/not-a-uuid",
            prefix + "scan-to/\(unitID)/not-a-uuid",
            prefix + "scan-to/\(unitID)/\(zoneID)/extra",
            prefix + String(repeating: "x", count: 300)
        ]
        for text in rejected {
            let url = try #require(URL(string: text))
            #expect(UseQuickRoute(url: url) == nil, "Accepted unexpected URL: \(text)")
        }
    }

    @Test func staleIDsAndMismatchedZonesFallBackWithoutImplicitSelection() {
        let target: UseQuickRoute = .scanTo(unitID: unitID, compartmentID: zoneID)
        #expect(target.resolved(availableItemIDs: [], availableUnitIDs: [], compartmentOwners: [:]) == .chooseStorageForScan)
        #expect(target.resolved(availableItemIDs: [], availableUnitIDs: [unitID], compartmentOwners: [zoneID: itemID]) == .chooseStorageForScan)
        #expect(target.resolved(availableItemIDs: [], availableUnitIDs: [unitID], compartmentOwners: [:]) == .chooseStorageForScan)
        #expect(target.resolved(availableItemIDs: [], availableUnitIDs: [unitID], compartmentOwners: [zoneID: unitID]) == .scanTo(unitID: unitID, compartmentID: zoneID))
        #expect(UseQuickRoute.item(itemID).resolved(availableItemIDs: [], availableUnitIDs: [], compartmentOwners: [:]) == .itemUnavailable)
        #expect(UseQuickRoute.item(itemID).resolved(availableItemIDs: [itemID], availableUnitIDs: [], compartmentOwners: [:]) == .item(itemID))
    }

    @Test func presentationQueueDoesNotInterruptOrDuplicateAndRejectsLateDismiss() throws {
        var queue = QuickRouteQueue()
        let result1 = queue.offer(.scan)
        #expect(result1)
        let result2 = !queue.offer(.scan)
        #expect(result2)
        let result3 = queue.take(ifCanPresent: false) == nil
        #expect(result3)
        let firstResult = queue.take(ifCanPresent: true)
        let first = try #require(firstResult)
        let result4 = !queue.offer(.scan)
        #expect(result4)
        let result5 = queue.offer(.manualAdd)
        #expect(result5)
        let result6 = !queue.offer(.goingBad)
        #expect(result6)
        let result7 = queue.take(ifCanPresent: true) == nil
        #expect(result7)
        queue.finish(first)
        let secondResult = queue.take(ifCanPresent: true)
        let second = try #require(secondResult)
        #expect(second.route == .manualAdd)
        queue.finish(first)
        #expect(queue.active == second)
        queue.finish(second)
        let result8 = queue.offer(.scan)
        #expect(result8)
        let replacementResult = queue.take(ifCanPresent: true)
        let replacement = try #require(replacementResult)
        queue.finish(first)
        #expect(queue.active == replacement)
    }

    private func localCalendar() -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 3600)!
        return calendar
    }

    private func snapshot() throws -> UseWidgetSnapshot {
        let calendar = localCalendar()
        let now = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 27, hour: 23, minute: 30)))
        return try #require(UseWidgetSnapshot.make(homeSummaryEnabled: true, itemCount: 6, attentionCount: 2, now: now, calendar: calendar))
    }

    @Test func snapshotExpiresAtLocalMidnightAndRedactsPrivateSurfaces() throws {
        let value = try snapshot()
        let now = value.generatedAt
        #expect(value.expiresAt.timeIntervalSince(now) == 30 * 60)
        #expect(value.presentation(surface: .home, homeSummaryEnabled: true, privacyRedacted: false, now: now) == .summary(itemCount: 6, attentionCount: 2))
        #expect(value.presentation(surface: .home, homeSummaryEnabled: false, privacyRedacted: false, now: now) == .generic)
        #expect(value.presentation(surface: .home, homeSummaryEnabled: true, privacyRedacted: true, now: now) == .generic)
        #expect(value.presentation(surface: .lockScreenOrUncertain, homeSummaryEnabled: true, privacyRedacted: false, now: now) == .generic)
        #expect(value.presentation(surface: .home, homeSummaryEnabled: true, privacyRedacted: false, now: value.expiresAt) == .unavailable)
        #expect(value.presentation(surface: .home, homeSummaryEnabled: true, privacyRedacted: false, now: now.addingTimeInterval(-1)) == .unavailable)
    }

    @Test func snapshotIsOptInAndRejectsInvalidCounts() throws {
        let now = try snapshot().generatedAt
        let calendar = localCalendar()
        #expect(UseWidgetSnapshot.make(homeSummaryEnabled: false, itemCount: 0, attentionCount: 0, now: now, calendar: calendar) == nil)
        #expect(UseWidgetSnapshot.make(homeSummaryEnabled: true, itemCount: 1, attentionCount: 2, now: now, calendar: calendar) == nil)
        #expect(UseWidgetSnapshot.make(homeSummaryEnabled: true, itemCount: -1, attentionCount: 0, now: now, calendar: calendar) == nil)
        #expect(UseWidgetSnapshot.make(homeSummaryEnabled: true, itemCount: 1, attentionCount: -1, now: now, calendar: calendar) == nil)
        #expect(UseWidgetSnapshot.make(homeSummaryEnabled: true, itemCount: UseWidgetSnapshot.maximumCount + 1, attentionCount: 0, now: now, calendar: calendar) == nil)
        #expect(UseWidgetSnapshot.make(homeSummaryEnabled: true, itemCount: 0, attentionCount: 0, now: now, calendar: calendar) != nil)
    }

    @Test func snapshotSerializationIsAggregateOnlyAndFailClosed() throws {
        let value = try snapshot()
        let data = try JSONEncoder().encode(value)
        #expect(UseWidgetSnapshot.decode(data) == value)
        let dictionary = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(Set(dictionary.keys) == Set(["version", "generatedAt", "expiresAt", "itemCount", "attentionCount"]))
        for (key, bad) in [("version", 2), ("attentionCount", 100), ("itemCount", -5)] {
            var modified = dictionary
            modified[key] = bad
            #expect(UseWidgetSnapshot.decode(try JSONSerialization.data(withJSONObject: modified)) == nil)
        }
        var modified = dictionary
        modified["expiresAt"] = value.generatedAt.timeIntervalSinceReferenceDate + 48 * 3600
        #expect(UseWidgetSnapshot.decode(try JSONSerialization.data(withJSONObject: modified)) == nil)
        modified = dictionary
        modified["profile"] = "Example"
        #expect(UseWidgetSnapshot.decode(try JSONSerialization.data(withJSONObject: modified)) == nil)
        #expect(UseWidgetSnapshot.decode(Data(repeating: 0, count: UseWidgetSnapshot.maximumBytes + 1)) == nil)
        #expect(UseWidgetSnapshot.decode(Data("invalid".utf8)) == nil)
    }
}
