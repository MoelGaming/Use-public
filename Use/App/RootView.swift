//
//  RootView.swift
//  Use
//
//  Created by Use project contributors on 04/08/2026.
//

import SwiftData
import SwiftUI

/// Root of the interface: four primary tabs under a floating glass navigation
/// plus modal routes. The scan action lives in the floating bar and is
/// reachable from every tab (PRD-HOM-004). See `docs/DESIGN_SYSTEM.md`
/// section 4.
struct RootView: View {
    @State private var router = AppRouter()
    @State private var undoCenter = RemovalUndoCenter()
    @State private var quickQueue = QuickRouteQueue()
    @Environment(\.appEnvironment) private var environment
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        @Bindable var router = router

        ZStack {
            tabContent
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            FloatingTabBar(selection: $router.selectedTab) {
                offerQuickRoute(.scan)
            }
            .padding(.horizontal, UseSpacing.gutter)
            .padding(.top, 6)
        }
        .environment(router)
        .environment(undoCenter)
        .sheet(item: $router.presentedRoute, onDismiss: finishQuickPresentation) { route in
            destination(for: route, router: router)
        }
        .task {
            await environment?.notificationCoordinator.refreshAfterInventoryChange()
            presentPendingRouteIfNeeded()
            drainQuickRoute()
        }
        .onOpenURL { url in
            if let quick = UseQuickRoute(url: url) { offerQuickRoute(quick) }
        }
        .onChange(of: environment?.notificationCoordinator.pendingRoute) {
            presentPendingRouteIfNeeded()
        }
        .onChange(of: router.localModalBlockers) { _, blockers in
            if blockers.isEmpty { drainQuickRoute() }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                Task { await environment?.notificationCoordinator.refreshAfterInventoryChange() }
                drainQuickRoute()
            }
        }
    }

    @ViewBuilder
    private var tabContent: some View {
        switch router.selectedTab {
        case .home: HomeView()
        case .storage: StorageView()
        case .meals: MealsView()
        case .insights: InsightsView()
        }
    }

    /// PRD-NOT-004: notification links and external quick routes navigate only.
    /// They cannot replace an existing sheet or pending unconfirmed draft.
    private func presentPendingRouteIfNeeded() {
        guard let route = environment?.notificationCoordinator.consumePendingRoute(),
              route == .goingBad else { return }
        offerQuickRoute(.goingBad)
    }

    private func offerQuickRoute(_ route: UseQuickRoute) {
        quickQueue.offer(route)
        drainQuickRoute()
    }

    private func drainQuickRoute() {
        guard let receipt = quickQueue.take(ifCanPresent:
            scenePhase == .active && router.presentedRoute == nil && router.localModalBlockers.isEmpty
        ) else { return }

        // Resolve IDs only on the active app side. If live reads fail,
        // resolution fails closed to unavailable or explicit location choice.
        var itemIDs: Set<UUID> = []
        var unitIDs: Set<UUID> = []
        var owners: [UUID: UUID] = [:]
        if let environment {
            switch receipt.route {
            case .item(let id):
                let target = id
                let descriptor = FetchDescriptor<FoodItemRecord>(predicate: #Predicate<FoodItemRecord> { $0.id == target })
                itemIDs = Set((try? environment.container.mainContext.fetch(descriptor))?.map(\.id) ?? [])
            case .scanTo:
                let units = (try? environment.storageRepository.units()) ?? []
                unitIDs = Set(units.map(\.id))
                for unit in units {
                    for zone in unit.compartments where zone.storageUnit?.id == unit.id {
                        owners[zone.id] = unit.id
                    }
                }
            default:
                break
            }
        }
        let resolved = receipt.route.resolved(
            availableItemIDs: itemIDs, availableUnitIDs: unitIDs, compartmentOwners: owners
        )
        let route: AppRoute
        switch resolved {
        case .scan: route = .scanBarcode
        case .manualAdd: route = .addItem
        case .goingBad: route = .goingBad
        case .item(let id): route = .itemDetail(id)
        case .itemUnavailable: route = .itemUnavailable
        case .scanTo(let unitID, let compartmentID):
            route = .scanTo(unitID: unitID, compartmentID: compartmentID)
        case .chooseStorageForScan: route = .chooseStorageForScan
        case .groceryMode: route = .groceryMode
        }
        router.present(route)
    }

    private func finishQuickPresentation() {
        if let active = quickQueue.active { quickQueue.finish(active) }
        drainQuickRoute()
    }

    @ViewBuilder
    private func destination(for route: AppRoute, router: AppRouter) -> some View {
        switch route {
        case .settings:
            SettingsView()
        case .setupGuide:
            SetupGuideView()
        case .addItem:
            AddItemView()
        case .scanBarcode:
            ScanFlowRootView()
        case .scanTo(let unitID, let compartmentID):
            ScanFlowRootView(initialDestination: GroceryDestination(unitID: unitID, compartmentID: compartmentID),
                             requireExplicitDestination: true)
        case .chooseStorageForScan:
            ScanFlowRootView(requireExplicitDestination: true)
        case .itemDetail(let id):
            NavigationStack {
                ItemDetailView(itemID: id)
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) { Button("Done") { router.dismiss() } }
                    }
            }
        case .itemUnavailable:
            NavigationStack {
                ContentUnavailableView("Item unavailable", systemImage: "tray",
                                       description: Text("That item is no longer in your inventory."))
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) { Button("Done") { router.dismiss() } }
                    }
            }
        case .groceryMode:
            GroceryFlowView()
        case .removalReason(let itemID):
            RemovalReasonSheet(itemID: itemID)
        case .editLayout(let unitID):
            EditLayoutView(unitID: unitID)
        case .goingBad:
            NavigationStack {
                GoingBadView()
                    .navigationDestination(for: UUID.self) { itemID in
                        ItemDetailView(itemID: itemID)
                    }
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) {
                            Button("Done") {
                                router.dismiss()
                            }
                            .accessibilityIdentifier("going-bad-done-button")
                        }
                    }
            }
        }
    }
}

#Preview {
    RootView()
        .environment(\.appEnvironment, AppEnvironment.preview())
        .modelContainer(PreviewStore.previewContainer)
}