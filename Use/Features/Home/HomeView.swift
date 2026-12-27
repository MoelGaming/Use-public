//
//  HomeView.swift
//  Use
//
//  Created by Use project contributors on 04/08/2026.
//

import SwiftData
import SwiftUI

/// Routes pushed from Home's own navigation stack.
enum HomeRoute: Hashable {
    case item(UUID)
    case goingBad
}

/// Landing tab with a full-bleed hero, overlapping content sheet, status pill,
/// and one contextual primary action. `docs/DESIGN_SYSTEM.md` section 3.
struct HomeView: View {
    @Environment(AppRouter.self) private var router
    @Environment(\.appEnvironment) private var environment

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    @AppStorage(LocalSetupPreferences.completedKey) private var setupCompleted = false
    @AppStorage(LocalSetupPreferences.initialsKey) private var profileInitials = "U"
    @Query private var units: [StorageUnitRecord]
    @Query private var items: [FoodItemRecord]

    @State private var path: [HomeRoute] = []

    var body: some View {
        NavigationStack(path: $path) {
            GeometryReader { viewport in
                let rows = urgentRows
                ScrollView {
                    LazyVStack(spacing: 0) {
                        hero(urgentCount: rows.count, viewportHeight: viewport.size.height)
                        contentSheet(rows: rows)
                            .padding(.top, -UseMetrics.sheetOverlap)
                        Color.clear.frame(height: UseSpacing.majorSection)
                    }
                }
                .background(UseColor.background.ignoresSafeArea())
                .toolbar(.hidden, for: .navigationBar)
            }
            .navigationDestination(for: HomeRoute.self) { route in
                switch route {
                case .item(let itemID):
                    ItemDetailView(itemID: itemID)
                case .goingBad:
                    GoingBadView()
                        .navigationDestination(for: UUID.self) { itemID in
                            ItemDetailView(itemID: itemID)
                        }
                }
            }
            .removalUndoBanner()
        }
    }

    // MARK: Hero

    /// Standard empty/fresh home retains a generous hero. An urgent or
    /// compact viewport yields space to the next action. The content is a
    /// minimum-height layout, never a fixed overlay that shrinks large text.
    private func hero(urgentCount: Int, viewportHeight: CGFloat) -> some View {
        let compact = verticalSizeClass == .compact || dynamicTypeSize.isAccessibilitySize
        let ratio: CGFloat = urgentCount > 0 ? 0.28 : 0.46
        let minimumHeight = compact ? 0 : viewportHeight * ratio
        return VStack(alignment: .leading, spacing: UseSpacing.base) {
            topControls
            Spacer(minLength: UseSpacing.cardSpacing)
            Text(urgentCount > 0 ? "Use what's urgent" : "Use it, don't bin it")
                .font(UseTypography.hero)
                .foregroundStyle(.white)
                .textCase(.uppercase)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text(
                urgentCount > 0
                    ? attentionTitle(urgentCount)
                    : "Fridge and freezer tracking that helps your food get eaten."
            )
            .font(UseTypography.heroSupporting)
            .foregroundStyle(.white)
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, UseSpacing.gutter)
        .padding(.top, UseSpacing.base)
        .padding(.bottom, UseSpacing.majorSection + UseMetrics.sheetOverlap)
        .frame(maxWidth: .infinity, minHeight: minimumHeight, alignment: .leading)
        .background {
            ZStack {
                HomeHeroArtwork()
                // Keep white hero text readable even as it grows upward.
                LinearGradient(
                    colors: [Color.black.opacity(0.35), Color.black.opacity(0.65)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                LinearGradient(
                    colors: [.clear, UseColor.background],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: UseMetrics.sheetOverlap * 2)
                .frame(maxHeight: .infinity, alignment: .bottom)
            }
            .ignoresSafeArea(edges: .top)
            .accessibilityHidden(true)
        }
    }

    private var topControls: some View {
        HStack(spacing: UseSpacing.base) {
            Button {
                router.present(.settings)
            } label: {
                Image(systemName: "line.3.horizontal")
                    .font(.system(size: 22, weight: .medium))
                    .foregroundStyle(.white)
                    .frame(width: UseMetrics.minimumTarget, height: UseMetrics.minimumTarget)
                    .contentShape(Rectangle())
                    .background(Color.black.opacity(0.25), in: Circle())
            }
            .accessibilityLabel("Settings")
            .accessibilityIdentifier("settings-button")

            Spacer()

            avatar
        }
    }

    /// Local avatar (36–40 pt gradient initials). The avatar does not imply
    /// an account.
    private var avatar: some View {
        Text(LocalSetupPreferences.displayInitials(profileInitials))
            .font(.system(size: 16, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: 40, height: 40)
            .background(
                LinearGradient(
                    colors: [Color(hex: 0x4CAF50), Color(hex: 0x00897B)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                in: Circle()
            )
            .overlay {
                Circle().stroke(Color.white.opacity(0.5), lineWidth: 1)
            }
            .accessibilityHidden(true)
    }

    // MARK: Content sheet

    private func contentSheet(rows: [GoingBadRow]) -> some View {
        VStack(alignment: .leading, spacing: UseSpacing.base) {
            sheetHeader(urgentCount: rows.count)

            if rows.isEmpty {
                if items.isEmpty {
                    primaryCTA(urgentCount: 0)
                    groceryAction
                    if !units.isEmpty && LocalSetupPreferences.shouldOfferGuide(completed: setupCompleted, hasItems: !items.isEmpty) {
                        Button("Continue setup guide") { router.present(.setupGuide) }
                            .frame(minHeight: UseMetrics.minimumTarget)
                            .accessibilityIdentifier("home-continue-setup")
                    }
                    emptyPanel
                } else {
                    allFreshNotice
                    primaryCTA(urgentCount: 0)
                    groceryAction
                    storageOverview
                }
            } else {
                // Next useful action and highest-priority items come before
                // the secondary storage summary.
                primaryCTA(urgentCount: rows.count)
                groceryAction
                attentionPreview(rows: rows)
                storageOverview
            }
        }
        .padding(UseSpacing.gutter)
        .padding(.top, UseSpacing.cardSpacing)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(UseColor.surface)
        .clipShape(
            UnevenRoundedRectangle(
                topLeadingRadius: UseMetrics.sheetRadius,
                topTrailingRadius: UseMetrics.sheetRadius
            )
        )
        .shadow(color: Color.black.opacity(0.06), radius: 12, y: -4)
    }

    @ViewBuilder
    private var groceryAction: some View {
            if !units.isEmpty {
                Button {
                    router.present(.groceryMode)
                } label: {
                    Label("Unload groceries", systemImage: "basket")
                        .frame(maxWidth: .infinity, minHeight: UseMetrics.minimumTarget, alignment: .leading)
                }
                .buttonStyle(.bordered)
                .accessibilityIdentifier("grocery-mode-entry")
            }
    }

    private func sheetHeader(urgentCount: Int) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: UseSpacing.cardSpacing) {
                foodHeading.fixedSize(horizontal: true, vertical: false)
                Spacer(minLength: UseSpacing.base)
                statusPill(urgentCount: urgentCount)
                    .fixedSize(horizontal: true, vertical: false)
            }
            VStack(alignment: .leading, spacing: UseSpacing.base) {
                foodHeading
                statusPill(urgentCount: urgentCount)
            }
        }
    }

    private var foodHeading: some View {
        HStack(spacing: UseSpacing.cardSpacing) {
            Image(systemName: "basket.fill")
                .font(.system(size: 18))
                .foregroundStyle(.white)
                .frame(width: 36, height: 36)
                .background(UseColor.fresh, in: RoundedRectangle(cornerRadius: 12))
                .accessibilityHidden(true)

            Text("Your food")
                .font(UseTypography.bodyBold)
                .foregroundStyle(UseColor.textPrimary)
                .accessibilityAddTraits(.isHeader)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func statusPill(urgentCount: Int) -> some View {
        StatusPill(title: statusTitle(urgentCount), systemImage: urgentCount > 0
                   ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
            .accessibilityIdentifier("home-status-pill")
    }

    private var emptyPanel: some View {
        VStack(spacing: UseSpacing.base) {
            MascotView()
                .padding(.top, UseSpacing.base)
            Text("Nothing stored yet")
                .font(UseTypography.bodyBold)
                .foregroundStyle(UseColor.textPrimary)
            Text("Add food, then use this screen to see what needs attention.")
                .font(UseTypography.supporting)
                .foregroundStyle(UseColor.textSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, UseSpacing.base)
    }

    private var storageOverview: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: UseSpacing.base) {
                overviewChip(count: fridgeCount, label: "in fridge", systemImage: "refrigerator.fill")
                    .fixedSize(horizontal: true, vertical: false)
                overviewChip(count: freezerCount, label: "in freezer", systemImage: "snowflake")
                    .fixedSize(horizontal: true, vertical: false)
            }
            VStack(alignment: .leading, spacing: UseSpacing.base) {
                overviewChip(count: fridgeCount, label: "in fridge", systemImage: "refrigerator.fill")
                overviewChip(count: freezerCount, label: "in freezer", systemImage: "snowflake")
            }
        }
    }

    private func overviewChip(count: Int, label: String, systemImage: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: systemImage)
                .font(.system(size: 12))
            Text("\(count) \(label)")
                .font(UseTypography.supporting)
                .fontWeight(.semibold)
        }
        .foregroundStyle(UseColor.textPrimary)
        .padding(.horizontal, UseSpacing.cardSpacing)
        .padding(.vertical, 6)
        .background(UseColor.background, in: Capsule())
    }

    /// Highest-priority items preview plus the Going Bad entry.
    private func attentionPreview(rows: [GoingBadRow]) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(rows.prefix(3)) { row in
                NavigationLink(value: HomeRoute.item(row.itemID)) {
                    attentionRow(row)
                }
            }

            Button {
                path.append(.goingBad)
            } label: {
                HStack(spacing: 6) {
                    Label("See everything needing attention", systemImage: "arrow.right.circle")
                        .font(UseTypography.bodyBold)
                        .foregroundStyle(UseColor.textPrimary)
                }
                .frame(maxWidth: .infinity, minHeight: UseMetrics.minimumTarget, alignment: .leading)
                .contentShape(Rectangle())
            }
            .accessibilityLabel("Going bad, \(statusTitle(rows.count))")
            .accessibilityIdentifier("home-going-bad-link")
        }
    }

    private func attentionRow(_ row: GoingBadRow) -> some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: UseSpacing.base))
            : AnyLayout(HStackLayout(spacing: UseSpacing.cardSpacing))
        return layout {
            HStack(spacing: UseSpacing.cardSpacing) {
                Image(systemName: categoryIcon(for: row))
                    .font(.system(size: 18))
                    .foregroundStyle(UseColor.fresh)
                    .frame(width: 36, height: 36)
                    .background(UseColor.freshTint, in: RoundedRectangle(cornerRadius: 12))
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text(row.name)
                        .font(UseTypography.bodyBold)
                        .foregroundStyle(UseColor.textPrimary)
                    Text(subtitle(for: row))
                        .font(UseTypography.supporting)
                        .foregroundStyle(UseColor.textSecondary)
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            FreshnessBadge(projection: row.projection)
        }
        .frame(maxWidth: .infinity, minHeight: UseMetrics.minimumTarget, alignment: .leading)
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private var allFreshNotice: some View {
        Label("Nothing needs attention right now.", systemImage: "checkmark.circle.fill")
            .font(UseTypography.body)
            .foregroundStyle(UseColor.textPrimary)
            .padding(.vertical, UseSpacing.base)
    }

    private func primaryCTA(urgentCount: Int) -> some View {
        let title = ctaTitle(urgentCount)
        return Button(action: { primaryAction(urgentCount: urgentCount) }) {
            HStack(spacing: UseSpacing.base) {
                Text(title)
                    .font(UseTypography.button)
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: UseSpacing.base)
                ZStack {
                    Circle().fill(UseColor.ctaTrailing)
                    Image(systemName: "arrow.right")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.white)
                }
                .frame(width: 36, height: 36)
            }
            .padding(.horizontal, UseSpacing.gutter)
            .padding(.vertical, UseSpacing.base)
            .frame(maxWidth: .infinity, minHeight: UseMetrics.ctaHeight)
            .background(UseColor.ctaBlack, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityIdentifier("home-primary-cta")
    }

    // MARK: Derived state

    private var urgentRows: [GoingBadRow] {
        GoingBadSorter.sorted(projectedRows).filter {
            switch $0.projection.state {
            case .requiresReview, .pastRecommendation, .dueToday, .useSoon: true
            case .fresh: false
            }
        }
    }

    private var projectedRows: [GoingBadRow] {
        guard let environment else { return [] }
        let now = environment.clock.now()
        let calendar = Calendar.current
        return items.map { item in
            GoingBadRow(
                itemID: item.id,
                name: item.genericName,
                projection: FreshnessProjector.project(item.storedRecommendation, now: now, calendar: calendar),
                unitName: item.storageUnit?.name ?? "Unassigned",
                compartmentName: item.compartment?.name
            )
        }
    }

    private var fridgeCount: Int {
        items.filter { $0.storageUnit?.kind == .fridge }.count
    }

    private var freezerCount: Int {
        items.filter { $0.storageUnit?.kind == .freezer }.count
    }

    private func attentionTitle(_ count: Int) -> String {
        count == 1 ? "1 item needs attention" : "\(count) items need attention"
    }

    private func statusTitle(_ urgentCount: Int) -> String {
        guard !items.isEmpty else { return "Nothing yet" }
        return urgentCount == 0 ? "All fresh" : attentionTitle(urgentCount)
    }

    private func ctaTitle(_ urgentCount: Int) -> String {
        if urgentCount > 0 { return "Review what's urgent" }
        if units.isEmpty { return "Set up your storage" }
        return items.isEmpty ? "Add your first item" : "Add an item"
    }

    private func primaryAction(urgentCount: Int) {
        if urgentCount > 0 {
            path.append(.goingBad)
        } else if units.isEmpty {
            router.present(.setupGuide)
        } else {
            router.present(.addItem)
        }
    }

    private func categoryIcon(for row: GoingBadRow) -> String {
        guard let item = items.first(where: { $0.id == row.itemID }) else {
            return "questionmark.circle"
        }
        return FoodCatalog.category(for: item.normalizedCategoryID).systemImage
    }

    private func subtitle(for row: GoingBadRow) -> String {
        var parts = [row.unitName]
        if let compartmentName = row.compartmentName {
            parts.append(compartmentName)
        }
        if let date = row.projection.recommendationDate {
            parts.append(HomeView.formatter.string(from: date))
        }
        return parts.joined(separator: " · ")
    }

    static let formatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter
    }()
}

#Preview {
    HomeView()
        .environment(AppRouter())
        .environment(RemovalUndoCenter())
        .environment(\.appEnvironment, AppEnvironment.preview())
        .modelContainer(PreviewStore.previewContainer)
}