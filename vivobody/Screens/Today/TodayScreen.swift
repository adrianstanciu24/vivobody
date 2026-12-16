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
    @Environment(\.dynamicTypeSize) var dynamicTypeSize
    @Environment(\.appDisplayLayout) private var displayLayout
    @Environment(\.scenePhase) private var scenePhase
    @State private var today = Calendar.current.startOfDay(for: .now)

    @AppStorage(SettingsKey.weightUnit)
    private var unitRaw: String = SettingsDefaults.weightUnit

    @AppStorage(SettingsKey.defaultRestSeconds)
    private var defaultRestSeconds: Int = SettingsDefaults.defaultRestSeconds

    var unit: WeightUnit {
        WeightUnit(rawValue: unitRaw) ?? .lb
    }

    /// Recent archived sessions (a ~45-day window), most-recent
    /// first. Drives the consistency strip, its session count, and
    /// the Up Next trained-today check. Deliberately windowed —
    /// lifetime aggregates (streak, PR sessions) come
    /// from the shared analytics cache, so Today never has to fault
    /// the whole archive. SwiftUI re-renders this screen automatically
    /// when a new session is inserted into the context.
    @Query var recentSessions: [WorkoutSession]

    /// The single most recent archived session, regardless of age —
    /// the "Last Workout" card must survive a long training gap that
    /// falls outside the recent window.
    @Query var latestSessions: [WorkoutSession]

    var latestSession: WorkoutSession? {
        latestSessions.first
    }

    /// All saved templates. Sorted on-the-fly into a most-recently-
    /// used-first list for the chip strip; the raw @Query order
    /// doesn't matter beyond identity.
    @Query var templates: [WorkoutTemplate]

    init(appState: AppState) {
        self.appState = appState

        // The window is anchored once at view construction. 45 days
        // comfortably covers the rolling two-week strip and the Up
        // Next lookback for any realistic app-resident stretch.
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
    @State var showMuscleMapDetails = false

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
        .environment(\.colorScheme, .dark)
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
        .sheet(isPresented: $showMuscleMapDetails) {
            MuscleMapDetailsSheet(report: appState.analytics.muscleMap)
        }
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
            // The body leads — your trained figure is the hero
            // and the readout's subject. Up Next then names the
            // scheduled plan with its last logged reference;
            // the pinned primary action remains the biggest,
            // first-thing-you-reach target. Consistency and Last
            // workout always follow, as placeholders before the
            // first archived workout.
            VStack(alignment: .leading, spacing: Space.section) {
                bodySection(upNext)

                workoutPlans(upNext)
                consistencySection
                lastWorkoutSection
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
                && !showMuscleMapDetails && !isStartRequested,
            workout: TodayBodyWorkout(
                upNext: upNext, active: barSession, latest: latestSession, restSeconds: defaultRestSeconds
            ),
            state: appState.analytics.development
        ) {
            showMuscleMapDetails = true
        }
    }

    @ViewBuilder
    func workoutPlans(_ upNext: UpNext) -> some View {
        let preview = barSession == nil ? makeUpNextSelection(
            upNext,
            outlook: appState.analytics.strength,
            defaultRestSeconds: defaultRestSeconds
        ) : nil
        NavigationLink(value: Route.templates) {
            TodayTemplatesLink(count: templates.count, showScheduleHint: preview == nil && barSession == nil)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("todayTemplates")
        .accessibilityHint("Create, schedule, or edit a workout template.")
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { templateLinkHeight = $0 }

        if let preview {
            TodayUpNextSection(
                presentation: preview.presentation,
                usesAccessibilityLayout: usesAccessibilityLayout
            ) {
                TemplateDetailScreen(template: preview.template, appState: appState)
            }
        }
    }

    var consistencySection: some View {
        TodayConsistencySection(
            workoutDates: workoutDates,
            prDates: prDates,
            streakText: streakText(appState.analytics.overview.streak)
        ) {
            ConsistencyScreen()
        }
    }

    var lastWorkoutSection: some View {
        TodayLastWorkoutSection(
            summary: latestSession.map { lastWorkoutSummary(for: $0) },
            unit: unit
        )
    }
}

#Preview("Today") {
    NavigationStack {
        TodayScreen(appState: AppState())
            .navigationTitle("Today")
    }
    .preferredColorScheme(.dark)
}
