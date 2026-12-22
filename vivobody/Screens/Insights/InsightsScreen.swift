//
//  InsightsScreen.swift
//  vivobody
//
//  Personal analytics as one ordered instrument scroll: Shape, Load, Rhythm, then
//  Balance. Each instrument keeps its own scope and dominant visual while
//  secondary distributions and the full balance roster live in drill-outs.
//  A wide, regular-width window lays the same cards in two lanes beside the
//  fold; every other window keeps one column.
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
            } else if let reports = appState.analytics.insightsReports, !hasQualifyingData(reports) {
                emptyState(hasArchivedWorkout: true)
            } else {
                DashboardLanesReader { lanes in
                    InsightsReport(reports: appState.analytics.insightsReports, lanes: lanes)
                }
            }
        }
        .screenBackground()
        .toolbar(.hidden, for: .navigationBar)
        .toolbarBackground(Surface.background, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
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
        }
    }

    private func emptyMessage(hasArchivedWorkout: Bool) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.xl) {
                InsightsAnatomy(heatmap: nil, pastMap: .constant(false))
                    .emptyStage
                    .padding(.top, Space.sm)

                EmptyTrainingMessage(
                    title: hasArchivedWorkout ? "Not enough data yet" : "No training logged yet",
                    detail: hasArchivedWorkout
                        ? "Log working sets in your next workout to see how your training compares."
                        : "Finish a workout to see which muscles you trained and track your load and consistency."
                )
                .accessibilityIdentifier("insightsEmptyState")
            }
            .padding(.horizontal, displayLayout.showsDashboardColumns ? 0 : Space.gutter)
            .padding(.bottom, Space.xxl)
        }
        .scrollBounceBehavior(.basedOnSize, axes: .vertical)
        .background(Surface.instrument)
    }
}

#Preview("Insights") {
    NavigationStack {
        InsightsScreen(appState: AppState())
            .navigationTitle("Insights")
    }
    .preferredColorScheme(.dark)
}
