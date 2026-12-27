// DORMANT SOURCE CANDIDATE. Not a member of the Use application target.
// Enable USE_NAVIGATION_WIDGET_TARGET only for an explicitly created Widget
// extension (after native build and signing review).
#if USE_NAVIGATION_WIDGET_TARGET
import Foundation
import SwiftUI
import WidgetKit

private struct NavigationWidgetEntry: TimelineEntry {
    let date: Date
}

/// Entirely static: no storage, inventory read, shared app group, network,
/// preferences or actual data in previews, snapshots and timelines.
private struct NavigationWidgetProvider: TimelineProvider {
    func placeholder(in context: Context) -> NavigationWidgetEntry {
        NavigationWidgetEntry(date: Date())
    }

    func getSnapshot(in context: Context, completion: @escaping (NavigationWidgetEntry) -> Void) {
        completion(NavigationWidgetEntry(date: Date()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<NavigationWidgetEntry>) -> Void) {
        completion(Timeline(entries: [NavigationWidgetEntry(date: Date())], policy: .never))
    }
}

/// A widget may only emit one of these two constant navigation destinations.
/// No URL is derived from text, an item record, or user input.
private enum NavigationWidgetAction {
    case scan
    case manual

    var kind: String {
        switch self {
        case .scan: "UseNavigationScan"
        case .manual: "UseNavigationManual"
        }
    }

    var title: String {
        switch self {
        case .scan: "Scan"
        case .manual: "Add manually"
        }
    }

    var symbol: String {
        switch self {
        case .scan: "barcode.viewfinder"
        case .manual: "plus.circle"
        }
    }

    var route: UseQuickRoute {
        switch self {
        case .scan: .scan
        case .manual: .manualAdd
        }
    }
}

private struct NavigationWidgetContent: View {
    @Environment(\.widgetFamily) private var family
    let action: NavigationWidgetAction

    var body: some View {
        layout
            .containerBackground(for: .widget) {
                Color.primary.opacity(0.06)
            }
            .widgetURL(action.route.url)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Open Use: \(action.title)")
    }

    @ViewBuilder
    private var layout: some View {
        switch family {
        case .accessoryInline:
            Label(action.title, systemImage: action.symbol)
        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                Image(systemName: action.symbol)
                    .font(.title2)
            }
        case .accessoryRectangular:
            Label(action.title, systemImage: action.symbol)
                .font(.headline)
        default:
            VStack(alignment: .leading, spacing: 8) {
                Image(systemName: action.symbol)
                    .font(.largeTitle)
                Text(action.title)
                    .font(.headline)
                Text("Open Use")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
    }
}

private struct UseNavigationWidget: Widget {
    let action: NavigationWidgetAction

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: action.kind, provider: NavigationWidgetProvider()) { _ in
            NavigationWidgetContent(action: action)
        }
        .configurationDisplayName(Text(action.title))
        .description(Text("Opens Use to continue. No item is saved by the widget."))
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryInline,
                            .accessoryCircular, .accessoryRectangular])
    }
}

/// Only the separately created extension may have this entry point.
@main
struct UseNavigationWidgetBundle: WidgetBundle {
    var body: some Widget {
        UseNavigationWidget(action: .scan)
        UseNavigationWidget(action: .manual)
#if USE_NAVIGATION_CONTROL_SCENE_READY
        UseScanControl()
        UseManualAddControl()
#endif
    }
}
#endif
