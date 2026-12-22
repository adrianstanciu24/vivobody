//
//  HistoryScreenSections.swift
//  vivobody
//
//  The current month keeps the paged archive below it; explicit filters show just their matching receipts.
//

import SwiftUI
import VivoKit

extension HistoryContent {
    // MARK: - Empty state

    private var emptyState: some View {
        let restore = appState.cloudSync.restore
        return VStack(alignment: .leading, spacing: Space.xl) {
            if restore.isVisible {
                EmptyTrainingMessage(
                    title: "Restoring your history",
                    detail: "Workouts from your other devices appear here as they arrive."
                )
                CloudRestoreStatus(phase: restore)
            } else {
                EmptyTrainingMessage(
                    title: "No workouts yet",
                    detail: "Finish your first workout or log one you’ve already done."
                )
                logWorkoutButton
            }
        }
        .padding(.horizontal, Space.gutter)
        .padding(.top, Space.xl)
    }

    // MARK: - Content

    func content(navigation: BrowserNavigation<UUID>) -> some View {
        let byDay = Dictionary(grouping: monthSessions) { calendar.startOfDay(for: $0.date) }
        let visible = selectedDay.map { byDay[$0] ?? [] } ?? monthSessions
        let includeArchive = selectedDay == nil && browsedMonth == nil
        let earlier = includeArchive ? sessions.filter { $0.date < month.start } : []
        let groups = Dictionary(grouping: earlier) {
            calendar.dateInterval(of: .month, for: $0.date)?.start ?? $0.date
        }

        return GeometryReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    HistoryCalendar(
                        month: month,
                        today: today,
                        earliest: oldestSessions.first?.date ?? month.start,
                        counts: byDay.mapValues(\.count),
                        showsTitle: !navigation.showsDetailBeside,
                        topInset: navigation.showsDetailBeside ? 0 : proxy.safeAreaInsets.top,
                        browsedMonth: $browsedMonth,
                        selectedDay: $selectedDay
                    )
                    if sessions.isEmpty {
                        emptyState
                    } else {
                        let records = appState.analytics.hasCoreReports || monthSessions.isEmpty
                            ? monthSessions.reduce(0) { $0 + appState.analytics.prExerciseIDs(for: $1.id).count }
                            : nil
                        TrainingTotals(
                            workouts: monthSessions.count,
                            seconds: monthSessions.reduce(0) { $0 + max(0, $1.duration) },
                            count: records,
                            label: records == 1 ? "Record" : "Records",
                            besideDetail: navigation.showsDetailBeside
                        )
                        .padding(.horizontal, Space.gutter)
                        logWorkoutButton
                            .padding(.horizontal, Space.gutter)
                            .padding(.vertical, Space.md)
                        logHeader(count: visible.count)
                        if visible.isEmpty {
                            Text("No workouts this month")
                                .foregroundStyle(Ink.secondary)
                                .padding(Space.gutter)
                        }
                        rows(visible, navigation: navigation)
                        ForEach(groups.keys.sorted(by: >), id: \.self) { date in
                            let workouts = groups[date] ?? []
                            let partial = hasMoreSessions && date == groups.keys.min()
                            heading(date.formatted(.dateTime.month(.wide).year()), count: partial ? nil : workouts.count, archive: true)
                                .padding(Space.gutter)
                            rows(workouts, navigation: navigation)
                        }
                        if includeArchive, hasMoreSessions {
                            InstrumentLoading(label: "Loading older workouts")
                                .padding(.horizontal, Space.gutter)
                                .padding(.vertical, Space.lg)
                                .id(earlier.last?.id ?? sessions.last?.id)
                                .onAppear(perform: loadMoreSessions)
                        }
                    }
                }
                .padding(.bottom, Space.xxl)
            }
            .background(Surface.instrument)
            .ignoresSafeArea(.container, edges: navigation.showsDetailBeside ? [] : .top)
            .scrollEdgeEffectStyle(.soft, for: .bottom)
        }
    }

    private func heading(_ title: String, count: Int?, archive: Bool = false) -> some View {
        HStack(alignment: .top, spacing: Space.sm) {
            Text(title.uppercased())
                .font(.system(.largeTitle, design: .rounded, weight: .bold))
                .tracking(-1.5)
                .foregroundStyle(Ink.studio)
                .accessibilityLabel(title)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier(archive ? "historyArchiveMonth" : "historyLogHeading")
            if let count {
                Text(count.formatted())
                    .font(.system(.headline, design: .rounded, weight: .bold))
                    .foregroundStyle(Tint.primaryText)
                    .fixedSize()
                    .padding(.top, Space.xs)
                    .accessibilityLabel(CountLabel.string(count, "workout"))
            }
        }
    }

    private func logHeader(count: Int) -> some View {
        let title = selectedDay?.formatted(.dateTime.month(.wide).day()) ?? "Workouts"
        return ViewThatFits(in: .horizontal) {
            HStack {
                heading(title, count: count)
                Spacer()
                showAllButton
            }
            VStack(alignment: .leading) {
                heading(title, count: count)
                showAllButton
            }
        }
        .frame(minHeight: 44)
        .padding(.horizontal, Space.gutter)
    }

    private var logWorkoutButton: some View {
        let enabled = catalogReady && appState.workout.canEditArchivedWorkout
        return PrimaryActionButton(
            instrument: true,
            title: "Log workout",
            icon: "plus",
            accent: Ink.studio,
            feedback: { Haptics.soft() }
        ) {
            showsManualLog = true
        }
        .accessibilityIdentifier("historyLogWorkout")
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.45)
    }

    @ViewBuilder
    private var showAllButton: some View {
        if selectedDay != nil {
            Button("Show all") { selectedDay = nil }
                .frame(minHeight: 44)
                .foregroundStyle(Tint.primaryText)
        }
    }

    private func rows(_ workouts: [WorkoutSession], navigation: BrowserNavigation<UUID>) -> some View {
        ForEach(workouts, id: \.id) { session in
            Button {
                navigation.open(session.id)
            } label: {
                SessionRow(
                    session: session,
                    unit: unit,
                    hasPR: appState.analytics.prSessionIDs.contains(session.id),
                    besideDetail: navigation.showsDetailBeside
                )
            }
            .buttonStyle(.plain)
            .browserRowSelection(navigation.isHighlighted(session.id))
            .contextMenu {
                Button(role: .destructive) {
                    requestDeletion(of: session, navigation: navigation, fromDetail: false)
                } label: {
                    Label("Delete workout", systemImage: "trash")
                }
            }
            .accessibilityHint("Opens workout details")
            .accessibilityAction(named: "Delete workout") {
                requestDeletion(of: session, navigation: navigation, fromDetail: false)
            }
            .padding(.horizontal, Space.gutter)
        }
    }
}
