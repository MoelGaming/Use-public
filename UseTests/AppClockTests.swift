//
//  AppClockTests.swift
//  UseTests
//
//  Created by Use project contributors on 04/08/2026.
//

import Foundation
import Testing
@testable import Use

struct AppClockTests {
    @Test func systemClockReturnsCurrentDate() {
        let clock = SystemClock()
        #expect(abs(clock.now().timeIntervalSinceNow) < 60)
    }
}
