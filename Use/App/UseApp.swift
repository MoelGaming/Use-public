//
//  UseApp.swift
//  Use
//
//  Created by Use project contributors on 04/08/2026.
//

import SwiftData
import SwiftUI

@main
struct UseApp: App {
    private let environment = AppEnvironment.live()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(\.appEnvironment, environment)
                .modelContainer(environment.container)
                .defaultAppStorage(environment.defaults)
        }
    }
}
