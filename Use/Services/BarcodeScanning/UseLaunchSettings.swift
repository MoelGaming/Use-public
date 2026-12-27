//
//  UseLaunchSettings.swift
//  Use
//
//  Created by Use project contributors on 06/08/2026.
//

import Foundation

/// Runtime mode selection for scanning. UI tests pass launch arguments to run
/// deterministic mock scans instead of the camera; the simulator cannot run
/// `DataScannerViewController` and a physical device is required for the live
/// path. See `docs/TEST_PLAN.md` section 4.
enum ScanMode: Equatable, Sendable {
    case live
    case mock
}

enum UseLaunchSettings {
    private static var arguments: [String] {
        ProcessInfo.processInfo.arguments
    }

    /// Each opted-in DEBUG simulator launch gets an empty isolated store.
    /// No release or physical-device launch can select the test store.
    static var isolatedUITestStore: Bool {
#if DEBUG && targetEnvironment(simulator)
        arguments.contains("-USE_UI_TEST_ISOLATED_STORE")
#else
        false
#endif
    }

    static var scanMode: ScanMode {
        if isolatedUITestStore { return .mock }
        guard let index = arguments.firstIndex(of: "-USE_SCAN_MODE"),
              arguments.indices.contains(index + 1) else {
            return .live
        }
        return arguments[index + 1] == "mock" ? .mock : .live
    }

    /// -USE_MOCK_BARCODE 5701234567890
    static var mockBarcode: String? {
        value(after: "-USE_MOCK_BARCODE")
    }

    /// -USE_MOCK_DATE_TEXT "Use by 31.08.2026|LOT 7" (multiple texts, `|` split)
    static var mockDateTexts: [String] {
        value(after: "-USE_MOCK_DATE_TEXT")?.split(separator: "|").map(String.init) ?? []
    }

    /// -USE_MOCK_LOOKUP_NAME "Yoghurt" forces a successful provider result.
    static var mockLookupName: String? {
        value(after: "-USE_MOCK_LOOKUP_NAME")
    }

    static var mockLookupCategory: String {
        value(after: "-USE_MOCK_LOOKUP_CATEGORY") ?? "unknown"
    }

    /// -USE_MOCK_CAMERA_DENIED forces the permission-denied path.
    static var mockCameraDenied: Bool {
        arguments.contains("-USE_MOCK_CAMERA_DENIED")
    }

    /// -USE_MOCK_LOOKUP_UNAVAILABLE forces the provider-failure path.
    static var mockLookupUnavailable: Bool {
        arguments.contains("-USE_MOCK_LOOKUP_UNAVAILABLE")
    }


    private static func value(after key: String) -> String? {
        guard let index = arguments.firstIndex(of: key), arguments.indices.contains(index + 1) else {
            return nil
        }
        return arguments[index + 1]
    }
}

/// Runtime mode selection for notifications. UI tests pass
/// `-USE_NOTIFICATION_MODE mock` so no real `UNUserNotificationCenter`
/// permission prompt or delivery happens in the simulator.
enum NotificationMode: Equatable, Sendable {
    case live
    case mock
}

extension UseLaunchSettings {
    static var notificationMode: NotificationMode {
        if isolatedUITestStore { return .mock }
        guard let index = arguments.firstIndex(of: "-USE_NOTIFICATION_MODE"),
              arguments.indices.contains(index + 1) else {
            return .live
        }
        return arguments[index + 1] == "mock" ? .mock : .live
    }

    /// -USE_MOCK_NOTIFICATION_DENIED forces the permission-denied state.
    static var mockNotificationDenied: Bool {
        arguments.contains("-USE_MOCK_NOTIFICATION_DENIED")
    }

    /// -USE_MOCK_NOTIFICATION_TAP seeds a notification deep link at launch so
    /// the Going Bad sheet is UI-testable without a real notification.
    static var mockNotificationTap: Bool {
        arguments.contains("-USE_MOCK_NOTIFICATION_TAP")
    }
}
