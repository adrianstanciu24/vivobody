//
//  InsightsScreen.swift
//  vivobody
//
//  Personal analytics as one ordered instrument scroll: Shape, Load, Rhythm, then
//  Balance. Each instrument keeps its own scope and dominant visual while
//  secondary distributions and the full balance roster live in drill-outs.
//  A wide, regular-width window lays the same cards in two lanes beside the
//  fold (InsightsCardLayout.swift); every other window keeps one column.
//  Free users see the same real-data instruments frozen beneath one shared
//  blur, while one persistent bottom action carries the purchase request.
//  An empty wide window keeps the first-use message in the leading lane and
//  a redacted sample readout in the trailing lane (InsightsEmptyDetail.swift).
//
import SwiftUI
import VivoKit

struct InsightsScreen: View {
    @Bindable var appState: AppState
    @Environment(\.appDisplayLayout) private var displayLayout

    var body: some View {
        Group {
            if !appState.analyticsArchiveHasSessions,
               appState.analytics.hasCoreReports
            {
                emptyState(hasArchivedWorkout: false)
            } else if let reports = appState.analytics.insightsReports {
                if !hasQualifyingData(reports) {
                    emptyState(hasArchivedWorkout: true)
                } else {
                    instrumentShell(reports: reports)
                }
            } else {
                loadingState
            }
        }
        .screenBackground()
        .toolbarBackground(Surface.background, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
    }

    // MARK: - Instrument shell

    private func instrumentShell(
        reports: SessionAnalytics.InsightsReports
    ) -> some View {
        let pro = appState.pro
        let onUnlock: (() -> Void)? = pro.isUnlocked ? nil : { pro.requestUnlock() }
        return Group {
            if displayLayout.showsDashboardColumns, #available(iOS 27.1, *) {
                InsightsCardLanes(reports: reports, onUnlock: onUnlock)
            } else {
                ScrollView(.vertical) {
                    InsightsCardColumn(reports: reports)
                        .proLocked(onUnlock != nil, title: "Insights", onUnlock: onUnlock)
                        .padding(.top, Space.lg)
                        .padding(.bottom, Space.xxl)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .contentMargins(.horizontal, Space.gutter, for: .scrollContent)
                .scrollBounceBehavior(.basedOnSize, axes: .vertical)
                .scrollEdgeEffectStyle(.soft, for: .bottom)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if let onUnlock {
                ProUnlockButton(price: pro.displayPrice, action: onUnlock)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, Space.sm)
            }
        }
    }

    // MARK: - Qualification and first use

    private func hasQualifyingData(
        _ reports: SessionAnalytics.InsightsReports
    ) -> Bool {
        reports.deep.consistency.hasActivity
            || reports.deep.dominance.hasAny
            || reports.deep.composition.totalSets > 0
            || reports.core.volume.contains { $0.allTimeEffectiveSets > 0 }
            || reports.core.load.currentLoad > 0
    }

    @ViewBuilder
    private func emptyState(hasArchivedWorkout: Bool) -> some View {
        if displayLayout.showsDashboardColumns, #available(iOS 27.1, *) {
            // Read outside the lanes: the fold stays put for both of them.
            GeometryReader { viewport in
                let lanes = DashboardLanes(
                    width: viewport.size.width,
                    divisions: viewport.reservedRegions(kind: .division).map(\.frame)
                )
                ZStack {
                    emptyMessage(hasArchivedWorkout: hasArchivedWorkout)
                        .horizontallyPlaced(in: lanes.leading)
                    InsightsEmptyDetail()
                        .horizontallyPlaced(in: lanes.trailing)
                }
            }
        } else {
            emptyMessage(hasArchivedWorkout: hasArchivedWorkout)
                .padding(.horizontal, Space.gutter)
        }
    }

    private func emptyMessage(hasArchivedWorkout: Bool) -> some View {
        VStack(spacing: Space.xl) {
            Spacer(minLength: Space.xxl)

            InsightsEmptyMark()
                .frame(width: 190, height: 150)
                .accessibilityHidden(true)

            VStack(spacing: Space.sm) {
                Text(hasArchivedWorkout ? "Not enough data yet" : "No training logged yet")
                    .font(Typography.title)
                    .foregroundStyle(Ink.primary)
                    .multilineTextAlignment(.center)
                    .accessibilityIdentifier("insightsEmptyState")

                Text(
                    hasArchivedWorkout
                        ? "Complete working sets in your next workout. Insights appear once your recent workouts include enough sets to compare."
                        : "Complete a workout and Insights will read back your load, consistency, and training shape."
                )
                .font(Typography.body)
                .foregroundStyle(Ink.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: Space.xxl)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var loadingState: some View {
        VStack(spacing: Space.lg) {
            InsightsEmptyMark(isLoading: true)
                .frame(width: 150, height: 118)
                .accessibilityHidden(true)
            ProgressView("Analyzing your workouts")
                .controlSize(.large)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityHint("Your training history is being analyzed")
    }
}

#Preview("Insights") {
    NavigationStack {
        InsightsScreen(appState: AppState())
            .navigationTitle("Insights")
    }
    .preferredColorScheme(.dark)
}
