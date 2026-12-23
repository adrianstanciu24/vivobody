//
//  TodayScreen.swift
//  vivobody
//
//  The app's home tab and sole owner of Today queries, navigation, and
//  drill-out presentation state. WorkoutStartFlow presents its start
//  sheets. Focused sections render immutable or explicit inputs around
//  one pinned action.
//  A wide, regular-width window splits the same sections into two panes
//  (TodaySplitContent.swift); every other window scrolls them in one column.
//

import Combine
import SwiftData
import SwiftUI
import VivoKit

struct TodayScreen: View {
    enum Route: Hashable {
        case templates
    }

    @Bindable var appState: AppState
    @Environment(\.catalogReady) var catalogReady
    @Environment(\.dynamicTypeSize) var dynamicTypeSize
    @Environment(\.appDisplayLayout) private var displayLayout
    @Environment(\.scenePhase) private var scenePhase
    @State private var today = Calendar.current.startOfDay(for: .now)

    @AppStorage(SettingsKey.defaultRestSeconds)
    private var defaultRestSeconds: Int = SettingsDefaults.defaultRestSeconds

    @Query var recentSessions: [WorkoutSession]

    @Query var latestSessions: [WorkoutSession]

    var latestSession: WorkoutSession? {
        latestSessions.first
    }

    @Query var templates: [WorkoutTemplate]

    init(appState: AppState) {
        self.appState = appState

        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let cutoff = calendar.date(byAdding: .day, value: -45, to: today) ?? today
        _recentSessions = Query(
            filter: #Predicate<WorkoutSession> {
                $0.completedAt != nil && $0.startedAt >= cutoff
            },
            sort: [SortDescriptor(\.completedAt, order: .reverse)]
        )

        var latest = FetchDescriptor<WorkoutSession>(
            predicate: #Predicate { $0.completedAt != nil },
            sortBy: [SortDescriptor(\.completedAt, order: .reverse)]
        )
        latest.fetchLimit = 1
        _latestSessions = Query(latest)
    }

    /// The figure's latched container reading. Sizing the viewport from the
    /// live scroll container made the model visibly re-scale ("zoom") on
    /// every layout pass; the latch changes only for a new width or a
    /// larger reading.
    @State var heroSizing = TodayHeroSizing()
    @State private var templateLinkHeight = Space.tapMin

    /// Opens the shared start flow: the fresh exercise picker or the chooser.
    @State var isStartRequested = false

    var body: some View {
        let upNext = UpNext.compute(
            templates: templates,
            sessions: recentSessions,
            load: appState.analytics.load,
            now: today
        )
        Group {
            if displayLayout.showsDashboardColumns, #available(iOS 27.1, *) {
                splitContent(upNext: upNext)
            } else {
                singleColumnContent(upNext: upNext)
            }
        }
        .background(Surface.instrument.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .onAppear { Haptics.prepare() }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in
            today = Calendar.current.startOfDay(for: .now)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                today = Calendar.current.startOfDay(for: .now)
            }
        }
        .workoutStartFlow(
            isRequested: $isStartRequested,
            workout: appState.workout,
            lastSession: latestSession,
            templates: sortedTemplates,
            scheduledTemplate: scheduledTemplate(in: upNext)
        )
    }

    /// At accessibility text sizes the body remains useful context,
    /// but it no longer consumes nearly a full viewport before the
    /// text-based training information begins.
    var usesAccessibilityLayout: Bool {
        dynamicTypeSize.isAccessibilitySize
    }

    // MARK: - Sections

    private func singleColumnContent(upNext: UpNext) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.section) {
                bodySection(upNext)
                workoutPlans
            }
            .padding(.top, Space.xs)
            .padding(.bottom, Space.xxl)
        }
        .contentMargins(.horizontal, Space.gutter, for: .scrollContent)
        .scrollBounceBehavior(.basedOnSize, axes: .vertical)
        .scrollIndicators(.hidden)
        .scrollEdgeEffectStyle(.soft, for: .bottom)
        // START is pinned in the native safe-area bar, never part of
        // the scroll. The bar insets the scroll content by its own
        // height at every text size, and the soft edge effect fades
        // content beneath it.
        .safeAreaBar(edge: .bottom, spacing: 0) {
            pinnedStartBar
                .onGeometryChange(for: CGSize.self) { $0.size } action: { size in
                    heroSizing.acceptPinnedBar(size)
                }
        }
        // The figure scrolls away as the title collapses here, so the
        // reading leaves out the top inset.
        .onGeometryChange(for: CGSize.self) { $0.size } action: { size in
            heroSizing.accept(TodayHeroSizing.Container(size: size))
        }
    }

    func bodySection(_ upNext: UpNext) -> some View {
        // Keep the template link above the pinned start bar on first visit.
        let reserved = displayLayout.showsDashboardColumns ? 0 : Space.section + templateLinkHeight
        let available = heroSizing.heroHeight(accessibility: usesAccessibilityLayout) - reserved
        return TodayBodySection(
            height: max(220, available),
            visible: appState.selectedTab == .today && !appState.workout.isWorkoutExpanded
                && !isStartRequested,
            workout: TodayBodyWorkout(
                upNext: upNext, active: barSession, latest: latestSession,
                templates: templates, restSeconds: defaultRestSeconds
            )
        )
        .environment(appState.todaySculpture)
    }

    @ViewBuilder
    var workoutPlans: some View {
        let scheduled = Set(templates.flatMap(\.scheduledWeekdays))
        let showHint = barSession == nil && scheduled.isEmpty &&
            !templates.contains { $0.lastUsedAt != nil && !$0.orderedExercises.isEmpty }
        NavigationLink(value: Route.templates) {
            TodayTemplatesLink(count: templates.count, showScheduleHint: showHint)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("todayTemplates")
        .disabled(!catalogReady)
        .accessibilityHint("Build a week, schedule workouts, or edit your routines.")
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { templateLinkHeight = $0 }

        TodayWeekSection(
            today: today,
            workouts: Dictionary(grouping: recentSessions) { Calendar.current.startOfDay(for: $0.date) }.mapValues(\.count),
            scheduledWeekdays: scheduled
        )

        if barSession == nil, let next = UpNext.following(templates: templates, today: today) {
            TodayUpNextSection(template: next.template, daysUntil: next.daysUntil, appState: appState)
                .disabled(!catalogReady)
        }
    }
}

#Preview("Today") {
    NavigationStack {
        TodayScreen(appState: AppState())
            .navigationTitle("Today")
    }
    .preferredColorScheme(.dark)
}
