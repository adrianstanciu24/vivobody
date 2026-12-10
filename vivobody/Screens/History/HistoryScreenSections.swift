//
//  HistoryScreenSections.swift
//  vivobody
//
//  Section view builders and derived/computed properties for
//  HistoryContent, extracted from the main file. The body and
//  stored properties remain in HistoryScreen.swift; the rendering
//  helpers and derived state live here.
//

import SwiftData
import SwiftUI
import VivoKit

extension HistoryContent {
    // MARK: - Empty state

    @ViewBuilder
    var emptyState: some View {
        let restore = appState.cloudSync.restore
        if restore.isVisible {
            ContentUnavailableView {
                Label("Restoring your history", systemImage: "icloud.and.arrow.down")
            } description: {
                Text("Workouts from your other devices appear here as they arrive.")
            } actions: {
                CloudRestoreStatus(phase: restore)
            }
        } else {
            ContentUnavailableView(
                "No workouts yet",
                systemImage: "figure.strengthtraining.traditional",
                description: Text("Finish your first workout and it lands here.")
            )
        }
    }

    // MARK: - Content

    func content(navigation: BrowserNavigation<UUID>) -> some View {
        let groups = groupedSessions
        let prSet = sessionsWithPR

        return ScrollView {
            LazyVStack(alignment: .leading, spacing: Space.section) {
                if showsWeeklyHero {
                    WeeklyHero(
                        comparison: recentSessions.weeklyComparison(),
                        averageRIR: thisWeekAverageRIR,
                        workoutDays: workoutDays,
                        prDays: prDays,
                        unit: unit
                    )
                    .settleIn(0)
                }

                ForEach(Array(groups.enumerated()), id: \.element.id) { index, group in
                    DateGroupSection(
                        group: group,
                        unit: unit,
                        prSessions: prSet,
                        navigation: navigation,
                        onDelete: { session in
                            requestDeletion(of: session, navigation: navigation, fromDetail: false)
                        }
                    )
                    .settleIn(index + 1)
                }

                // Keyset-style paging: the trigger materializes only
                // once the lazy stack actually reaches the bottom of
                // the loaded window, then the parent raises the fetch
                // limit by one page.
                if hasMoreSessions {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, Space.lg)
                        .onAppear(perform: loadMoreSessions)
                        .accessibilityLabel("Loading older workouts")
                }
            }
            .padding(.top, Space.xs)
            .padding(.bottom, Space.xxl)
        }
        .contentMargins(.horizontal, Space.gutter, for: .scrollContent)
        .scrollBounceBehavior(.basedOnSize, axes: .vertical)
        .scrollEdgeEffectStyle(.soft, for: .bottom)
    }

    // MARK: - Derived

    /// Hero card only appears once the user has any logged activity
    /// in the current or prior week. Avoids a "0 / 0 / 0" tile
    /// for brand-new users on session #1.
    var showsWeeklyHero: Bool {
        recentSessions.weeklyComparison().hasAnyActivity
    }

    /// Grouped sessions, ordered most-recent bucket first. Buckets:
    /// Today, Yesterday, Earlier this week, Last week, then by
    /// calendar month for anything older.
    var groupedSessions: [HistoryDateGroup] {
        HistoryDateGroup.build(from: sessions)
    }

    /// IDs of sessions in which at least one exercise hit a new
    /// all-time strength record at the moment it was logged — read
    /// from the shared analytics cache, which performs the archive
    /// walk once per data change instead of on every render.
    var sessionsWithPR: Set<UUID> {
        appState.analytics.prSessionIDs
    }

    /// Every recent calendar day (start-of-day) on which at least one
    /// session was logged. Drives the week-cadence strip in the hero,
    /// which only renders the current week.
    var workoutDays: Set<Date> {
        recentSessions.trainingDays()
    }

    /// Days (start-of-day) on which a PR was set. Passed to the
    /// cadence strip so PR dots can pulsate.
    var prDays: Set<Date> {
        recentSessions.prDays(prSessionIDs: sessionsWithPR)
    }

    /// Mean reps-in-reserve over this week's rated sets; nil when none.
    var thisWeekAverageRIR: Double? {
        recentSessions.averageRIR()
    }
}
