//
//  InsightsView.swift
//  Use
//
//  Created by Use project contributors on 04/08/2026.
//

import SwiftData
import SwiftUI

/// Local removal statistics dashboard (PRD-INS-001..003). All numbers derive
/// from durable history records; nothing here claims money or environmental
/// savings, and wording stays neutral rather than guilt-based.
struct InsightsView: View {
    @Environment(\.appEnvironment) private var environment
    @Query(sort: \FoodHistoryEventRecord.removedAt, order: .reverse)
    private var history: [FoodHistoryEventRecord]

    var body: some View {
        NavigationStack {
            Group {
                if history.isEmpty {
                    ContentUnavailableView {
                        Label("No history yet", systemImage: "chart.bar")
                    } description: {
                        Text("Items you remove will appear here as used, thrown away, given away, or past their date.")
                    }
                    .accessibilityIdentifier("insights-empty-state")
                } else {
                    dashboard
                }
            }
            .navigationTitle("Insights")
        }
    }

    private var dashboard: some View {
        List {
            Section("Removed items") {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: UseSpacing.base), GridItem(.flexible(), spacing: UseSpacing.base)], spacing: UseSpacing.base) {
                    StatCard(
                        title: "Used",
                        count: stats.usedCount,
                        systemImage: "checkmark",
                        tint: UseColor.freshTint,
                        foreground: UseColor.fresh,
                        identifier: "insights-used-count"
                    )
                    StatCard(
                        title: "Thrown away",
                        count: stats.thrownAwayCount,
                        systemImage: "trash",
                        tint: UseColor.pastRecommendationTint,
                        foreground: UseColor.pastRecommendation,
                        identifier: "insights-thrown-away-count"
                    )
                    StatCard(
                        title: "Past its date",
                        count: stats.expiredCount,
                        systemImage: "calendar.badge.exclamationmark",
                        tint: UseColor.useSoonTint,
                        foreground: UseColor.useSoon,
                        identifier: "insights-expired-count"
                    )
                    StatCard(
                        title: "Given away",
                        count: stats.donatedCount,
                        systemImage: "heart",
                        tint: UseColor.freshTint,
                        foreground: UseColor.fresh,
                        identifier: "insights-donated-count"
                    )
                }
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            }

            Section {
                if let usedFraction = stats.usedFraction {
                    VStack(alignment: .leading, spacing: UseSpacing.base) {
                        wasteBar(usedFraction: usedFraction)
                        Text("Used \(percentText(usedFraction)) · Not used \(percentText(1 - usedFraction))")
                            .font(UseTypography.countdown)
                            .foregroundStyle(UseColor.textPrimary)
                    }
                } else {
                    Text("No used or wasted items recorded yet.")
                        .font(UseTypography.body)
                        .foregroundStyle(UseColor.textSecondary)
                }
            } header: {
                Text("Used vs. wasted")
            } footer: {
                Text("Not used counts items thrown away or past their date. Given-away items are not waste.")
            }

            Section("Last 7 days") {
                Text("\(weeklyUsedText) used · \(weeklyWastedText) not used")
                    .font(UseTypography.body)
                    .foregroundStyle(UseColor.textPrimary)
            }

            Section("Streak") {
                HStack(spacing: UseSpacing.cardSpacing) {
                    Image(systemName: "flame.fill")
                        .font(.system(size: 18))
                        .foregroundStyle(UseColor.useSoon)
                        .frame(width: 36, height: 36)
                        .background(UseColor.useSoonTint, in: RoundedRectangle(cornerRadius: 12))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(streakText)
                            .font(UseTypography.bodyBold)
                            .foregroundStyle(UseColor.textPrimary)
                        Text("Days in a row with at least one item used.")
                            .font(UseTypography.supporting)
                            .foregroundStyle(UseColor.textSecondary)
                    }
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("insights-streak-value")
            }

            Section("Wasted most often") {
                if stats.topWastedCategories.isEmpty {
                    Text("Category trends appear after a few more removals.")
                        .font(UseTypography.supporting)
                        .foregroundStyle(UseColor.textSecondary)
                } else {
                    ForEach(stats.topWastedCategories, id: \.categoryID) { category in
                        HStack {
                            Image(systemName: FoodCatalog.category(for: category.categoryID).systemImage)
                                .font(.system(size: 15))
                                .foregroundStyle(UseColor.pastRecommendation)
                                .frame(width: 28, height: 28)
                                .background(UseColor.pastRecommendationTint, in: RoundedRectangle(cornerRadius: 8))
                            Text(FoodCatalog.category(for: category.categoryID).title)
                                .font(UseTypography.body)
                                .foregroundStyle(UseColor.textPrimary)
                            Spacer()
                            Text("\(category.count)")
                                .font(UseTypography.countdown)
                                .foregroundStyle(UseColor.textSecondary)
                        }
                        .frame(minHeight: UseMetrics.minimumTarget)
                        .accessibilityIdentifier("insights-wasted-category-\(category.categoryID)")
                    }
                }
            }
        }
    }

    private func wasteBar(usedFraction: Double) -> some View {
        GeometryReader { geo in
            HStack(spacing: 0) {
                Rectangle()
                    .fill(UseColor.fresh)
                    .frame(width: geo.size.width * usedFraction)
                Rectangle()
                    .fill(UseColor.pastRecommendation.opacity(0.7))
            }
            .clipShape(Capsule())
        }
        .frame(height: 10)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Used versus wasted")
        .accessibilityValue("Used \(stats.usedCount) of \(stats.usedCount + stats.wastedCount) tracked removals")
        .accessibilityIdentifier("insights-waste-bar")
    }

    private var stats: InsightsStatistics {
        InsightsCalculator.calculate(
            events: history.map {
                HistoryEventInput(
                    categoryID: $0.normalizedCategoryIDSnapshot,
                    removalReason: $0.removalReason,
                    removedAt: $0.removedAt
                )
            },
            now: environment?.clock.now() ?? Date(),
            calendar: .current
        )
    }

    private var streakText: String {
        stats.usedStreakDays == 0
            ? "No streak yet"
            : "\(stats.usedStreakDays)-day used streak"
    }

    private var weeklyUsedText: String {
        "\(stats.usedThisWeek)"
    }

    private var weeklyWastedText: String {
        "\(stats.wastedThisWeek)"
    }

    private func percentText(_ fraction: Double) -> String {
        "\(Int((fraction * 100).rounded()))%"
    }
}

private struct StatCard: View {
    let title: String
    let count: Int
    let systemImage: String
    let tint: Color
    let foreground: Color
    let identifier: String

    var body: some View {
        VStack(alignment: .leading, spacing: UseSpacing.base) {
            Image(systemName: systemImage)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(foreground)
                .frame(width: 32, height: 32)
                .background(tint, in: RoundedRectangle(cornerRadius: 10))
            Text("\(count)")
                .font(UseTypography.sectionTitle)
                .foregroundStyle(UseColor.textPrimary)
            Text(title)
                .font(UseTypography.supporting)
                .foregroundStyle(UseColor.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(UseSpacing.cardSpacing)
        .background(UseColor.surface, in: RoundedRectangle(cornerRadius: UseMetrics.cardRadius))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title), \(count)")
        .accessibilityIdentifier(identifier)
    }
}

#Preview {
    InsightsView()
        .environment(\.appEnvironment, AppEnvironment.preview())
        .modelContainer(PreviewStore.previewContainer)
}