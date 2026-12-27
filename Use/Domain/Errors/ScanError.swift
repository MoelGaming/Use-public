//
//  ScanError.swift
//  Use
//
//  Created by Use project contributors on 06/08/2026.
//

import Foundation

/// Typed scanning failures mapped to user-facing copy. Expected states such as
/// an unknown barcode or missing OCR text are NOT errors. See
/// `docs/ARCHITECTURE.md` section 15.
enum ScanError: LocalizedError, Equatable {
    case permissionDenied
    case cameraUnavailable
    case noRecognition
    case providerUnavailable(String)
    case cancelled
    case invalidDate

    var errorDescription: String? {
        switch self {
        case .permissionDenied:
            "Camera access is turned off. You can keep adding items manually."
        case .cameraUnavailable:
            "The camera is not available right now. You can keep adding items manually."
        case .noRecognition:
            "No barcode or date was recognized. Try again or continue manually."
        case .providerUnavailable(let message):
            "Product lookup is unavailable. \(message) You can continue manually."
        case .cancelled:
            nil
        case .invalidDate:
            "That date could not be recognized. Enter it manually."
        }
    }
}
