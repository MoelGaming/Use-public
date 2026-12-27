//
//  HapticFeedback.swift
//  Use
//
//  Created by Use project contributors on 05/08/2026.
//

import UIKit

/// Thin service for haptic feedback so views never touch generators directly.
/// The simulator provides no physical feedback; physical-device checks are
/// required per `docs/TEST_PLAN.md` section 1.
@MainActor
protocol HapticFeedback {
    func dropAccepted()
    func dropRejected()
    func layoutSaved()
}

@MainActor
struct SystemHapticFeedback: HapticFeedback {
    private let acceptanceGenerator = UIImpactFeedbackGenerator(style: .medium)
    private let rejectionGenerator = UIImpactFeedbackGenerator(style: .rigid)

    func dropAccepted() {
        acceptanceGenerator.impactOccurred()
    }

    func dropRejected() {
        rejectionGenerator.impactOccurred()
    }

    func layoutSaved() {
        acceptanceGenerator.impactOccurred()
    }
}
