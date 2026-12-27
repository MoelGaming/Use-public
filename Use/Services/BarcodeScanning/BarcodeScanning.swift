//
//  BarcodeScanning.swift
//  Use
//
//  Created by Use project contributors on 06/08/2026.
//

import AVFoundation
import Foundation
import VisionKit

/// Camera state as the scan flow needs it, without exposing AVFoundation to
/// views. See `docs/PRIVACY.md` section 4.
enum CameraAuthorizationStatus: Equatable, Sendable {
    case notDetermined
    case authorized
    case denied
    case restricted
}

/// Lifecycle abstraction for the camera. Mock implementations let previews and
/// UI tests exercise permission and scanning behavior deterministically.
@MainActor
protocol BarcodeScanning {
    var isSupported: Bool { get }
    var authorization: CameraAuthorizationStatus { get }
    func requestAuthorization() async -> CameraAuthorizationStatus
}

/// Live camera capability and permission via AVFoundation. Actual scanning
/// runs in `DataScannerViewController` (VisionKit) and stops when its hosting
/// view disappears.
@MainActor
struct LiveBarcodeScanner: BarcodeScanning {
    var isSupported: Bool {
        // Hardware capability only: permission is checked separately by the flow.
        // Temporary availability is checked by the live host after permission.
        DataScannerViewController.isSupported
    }

    var authorization: CameraAuthorizationStatus {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .notDetermined: .notDetermined
        case .authorized: .authorized
        case .denied: .denied
        case .restricted: .restricted
        @unknown default: .restricted
        }
    }

    func requestAuthorization() async -> CameraAuthorizationStatus {
        _ = await AVCaptureDevice.requestAccess(for: .video)
        return authorization
    }
}

/// Deterministic scanner state for previews and mock-mode UI tests. Never
/// touches the camera.
@MainActor
struct MockBarcodeScanner: BarcodeScanning {
    let denied: Bool

    init(denied: Bool = false) {
        self.denied = denied
    }

    var isSupported: Bool { true }
    var authorization: CameraAuthorizationStatus { denied ? .denied : .authorized }

    func requestAuthorization() async -> CameraAuthorizationStatus {
        denied ? .denied : .authorized
    }
}
