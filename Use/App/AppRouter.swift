//
//  AppRouter.swift
//  Use
//
//  Created by Use project contributors on 04/08/2026.
//

import SwiftUI

/// Primary destinations of the app. See `docs/ARCHITECTURE.md` section 6.
enum AppTab: String, CaseIterable, Identifiable {
    case home
    case storage
    case meals
    case insights

    var id: Self { self }

    var title: String {
        switch self {
        case .home: "Home"
        case .storage: "Storage"
        case .meals: "Meals"
        case .insights: "Insights"
        }
    }

    var systemImage: String {
        switch self {
        case .home: "house.fill"
        case .storage: "refrigerator.fill"
        case .meals: "fork.knife"
        case .insights: "chart.bar.fill"
        }
    }
}

/// Modal destinations. Scan flows land in the `scanBarcode` route; the daily
/// summary notification deep-links into `goingBad` (PRD-NOT-004).
enum AppRoute: Hashable, Identifiable {
    case settings
    case setupGuide
    case addItem
    case scanBarcode
    case scanTo(unitID: UUID, compartmentID: UUID?)
    case chooseStorageForScan
    case itemDetail(UUID)
    case itemUnavailable
    case groceryMode
    case removalReason(UUID)
    case editLayout(UUID)
    case goingBad

    var id: Self { self }
}

/// Typed navigation state. Scan is a modal flow, not a fifth tab.
@Observable
final class AppRouter {
    var selectedTab: AppTab = .home
    var presentedRoute: AppRoute?
    private(set) var localModalBlockers: Set<UUID> = []

    func setLocalModalBlocked(_ blocked: Bool, id: UUID) {
        if blocked { localModalBlockers.insert(id) }
        else { localModalBlockers.remove(id) }
    }

    func present(_ route: AppRoute) {
        presentedRoute = route
    }

    func dismiss() {
        presentedRoute = nil
    }
}


/// Cooperating local editors hold a non-persistent token for as long as
/// their sheet/dialog is active. External quick routes remain queued, never
/// replace a local user's edit. Native transitions still require UI tests.
private struct QuickRouteBlocker: ViewModifier {
    @Environment(AppRouter.self) private var router: AppRouter?
    @State private var id = UUID()
    let blocked: Bool

    func body(content: Content) -> some View {
        content
            .onChange(of: blocked, initial: true) { _, value in
                router?.setLocalModalBlocked(value, id: id)
            }
            .onDisappear {
                router?.setLocalModalBlocked(false, id: id)
            }
    }
}

extension View {
    func blocksQuickRoutes(_ blocked: Bool) -> some View {
        modifier(QuickRouteBlocker(blocked: blocked))
    }
}
