//
//  AppClock.swift
//  Use
//
//  Created by Use project contributors on 04/08/2026.
//

import Foundation

/// Injectable clock so date-dependent behavior is deterministic in tests.
protocol AppClock: Sendable {
    func now() -> Date
}

/// The production clock backed by the system.
struct SystemClock: AppClock {
    func now() -> Date {
        Date()
    }
}
