// DORMANT SOURCE CANDIDATE. Do not assign to targets or enable until
// the app's one authenticated scene handler has been integrated and
// tested on iOS 26+. No repository, network or inventory dependency.
#if USE_NAVIGATION_CONTROL_TYPES
import AppIntents
import Foundation
import SwiftUI

enum UseNavigationControlTarget: String, AppEnum {
    case scan
    case manual

    static let typeDisplayRepresentation = TypeDisplayRepresentation("Use destination")
    static let caseDisplayRepresentations: [Self: DisplayRepresentation] = [
        .scan: DisplayRepresentation("Scan"),
        .manual: DisplayRepresentation("Add manually")
    ]

    var route: UseQuickRoute {
        switch self {
        case .scan: .scan
        case .manual: .manualAdd
        }
    }
}

/// Requires authentication and foreground presentation. AppIntents sends the
/// typed value to the app's scene, not to an extension-owned mutable singleton.
struct UseNavigationOpenIntent: OpenIntent, TargetContentProvidingIntent {
    static let title: LocalizedStringResource = "Open Use"
    static let supportedModes: IntentModes = .foreground(.immediate)
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication
    static let sceneIdentifier = "UseQuickNavigation"

    @Parameter(title: "Destination")
    var target: UseNavigationControlTarget

    var contentIdentifier: String { Self.sceneIdentifier }

    init() { target = .scan }
    init(target: UseNavigationControlTarget) { self.target = target }

    func perform() async throws -> some IntentResult {
#if USE_NAVIGATION_CONTROL_SCENE_READY
        // The scene handler receives the typed navigation request before this
        // method. It must queue/gate it; this intent never mutates app data.
        return .result()
#else
        // Do not report a working control when the scene bridge is not enabled.
        throw NavigationControlUnavailable()
#endif
    }
}

private struct NavigationControlUnavailable: LocalizedError {
    var errorDescription: String? { "Open Use directly to continue." }
}

/// Containing app only: connect the closure to the existing typed queue
/// (not to a repository or direct camera start). The handler may run before
/// the scene becomes active, so the existing queue must enforce foreground,
/// active modal and duplicate-receipt checks at consumption time.
#if USE_NAVIGATION_CONTROL_SCENE_READY && !USE_NAVIGATION_WIDGET_TARGET
extension View {
    func receiveUseNavigationControl(
        enqueue: @escaping @MainActor (UseQuickRoute) -> Void
    ) -> some View {
        handlesExternalEvents(
            preferring: [UseNavigationOpenIntent.sceneIdentifier],
            allowing: [UseNavigationOpenIntent.sceneIdentifier]
        )
        .onAppIntentExecution(UseNavigationOpenIntent.self) { intent in
            enqueue(intent.target.route)
        }
    }
}
#endif

#if USE_NAVIGATION_WIDGET_TARGET && USE_NAVIGATION_CONTROL_SCENE_READY
import WidgetKit

struct UseScanControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "UseScanControl") {
            ControlWidgetButton(action: UseNavigationOpenIntent(target: .scan)) {
                Label("Scan", systemImage: "barcode.viewfinder")
            }
        }
        .displayName("Scan in Use")
        .description("Open Use to scan and review a food item.")
    }
}

struct UseManualAddControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "UseManualAddControl") {
            ControlWidgetButton(action: UseNavigationOpenIntent(target: .manual)) {
                Label("Add manually", systemImage: "plus.circle")
            }
        }
        .displayName("Add food in Use")
        .description("Open Use to enter a food item manually.")
    }
}
#endif
#endif
