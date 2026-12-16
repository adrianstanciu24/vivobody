//
//  AppRoot.swift
//  vivobody
//
//  Top-level container. Presents the process-wide AppState (tab selection +
//  Spotlight presentation) that VivobodyApp creates, and wires together three
//  native iOS 26 chrome elements:
//
//    1. Five-tab TabView with Tab(…) — Liquid Glass floating tab bar, large
//       per-tab nav titles, minimize-on-scroll behavior.
//    2. .tabViewBottomAccessory — the MiniBar pill that sits above
//       the tab bar whenever a workout is running. Tapping it expands
//       the workout back to the full screen. Inspired by Music's
//       MiniPlayer. Suppressed on Today, where the pinned CTA itself
//       becomes the resume control rather than stacking a third bar.
//    3. The focused ActiveWorkoutScreen when the workout is expanded.
//       Presented as a .large sheet with a grabber so swipe-down minimizes
//       it back to the MiniBar (Music-style). A window that splits the
//       dashboards, or a device with a hinge in any pose, gets a full-window
//       cover instead, which zooms from the resume control and splits the
//       workout at the fold. One presentation lasts through a fold or an
//       unfold, so the workout only resizes.
//
//  Session lifetime vs. presentation lifetime are intentionally
//  decoupled here: `workout.activeSession != nil` controls whether a
//  compact form of the workout exists at all; `workout.isWorkoutExpanded`
//  controls whether the full screen is presented. A workout can be
//  minimized and resumed any number of times before it's archived.
//
//  Every external entry point becomes an IncomingAction dispatched through
//  workout.handle(_:) — the single routing site. URL scheme, Handoff, and
//  Spotlight taps are parsed in ExternalActionHandlers; they and App Intents
//  (widgets, controls, Siri) wait in AppIntentRouter, which AppRoot attaches
//  once the active workout is restored. WorkoutPresentationModifier presents the
//  workout screen, and AppScenePhaseEffects runs scene-phase and CloudKit
//  import side effects.
//

import SwiftData
import SwiftUI
import VivoKit

private enum CatalogPreparationState {
    case preparing
    case ready
    case failed
}

struct AppRoot: View {
    let analyticsSnapshotStore: AnalyticsSnapshotStore
    let catalogReconciliationStore: CatalogReconciliationStore
    let spotlightIndexStore: SpotlightIndexStore
    private let router: AppIntentRouter

    init(
        analyticsSnapshotStore: AnalyticsSnapshotStore,
        catalogReconciliationStore: CatalogReconciliationStore,
        spotlightIndexStore: SpotlightIndexStore,
        appState: AppState,
        router: AppIntentRouter
    ) {
        self.analyticsSnapshotStore = analyticsSnapshotStore
        self.catalogReconciliationStore = catalogReconciliationStore
        self.spotlightIndexStore = spotlightIndexStore
        _appState = Bindable(appState)
        self.router = router
    }

    #if DEBUG
        init(previewContainer: ModelContainer) {
            analyticsSnapshotStore = AnalyticsSnapshotStore(
                modelContainer: previewContainer
            )
            catalogReconciliationStore = CatalogReconciliationStore(
                modelContainer: previewContainer
            )
            spotlightIndexStore = SpotlightIndexStore(
                modelContainer: previewContainer
            )
            let appState = AppState()
            _appState = Bindable(appState)
            router = AppIntentRouter(appState: appState, container: previewContainer)
        }
    #endif

    @Bindable private var appState: AppState
    @State private var catalogPreparationState: CatalogPreparationState =
        CatalogLaunchReconciler.requiresReconciliation() ? .preparing : .ready
    @State private var catalogPreparationAttempt = 0
    @State private var removedCatalogItemIDs: [UUID] = []
    @State private var displayLayout: AppDisplayLayout = .compact
    @State private var hasHinge = false
    @State private var todayPath: [TodayScreen.Route] = []
    @Namespace private var workoutTransition
    @Environment(\.modelContext) private var modelContext

    /// The user's light/dark/system choice. Drives the whole window's
    /// color scheme (system resolving to nil so the OS decides).
    /// Applied at the top of the view tree so the navigation bar's
    /// large titles and the status bar recolor with it.
    @AppStorage(SettingsKey.appearance)
    private var appearanceRaw: String = SettingsDefaults.appearance

    private var appearance: AppAppearance {
        AppAppearance(rawValue: appearanceRaw) ?? .system
    }

    /// The status bar takes its contrast from the window, not the stage's environment.
    private var windowScheme: ColorScheme? {
        if onboardingCompleted, catalogPreparationState == .ready,
           (appState.selectedTab == .today && todayPath.isEmpty) || appState.selectedTab == .insights,
           !appState.workout.isWorkoutExpanded
        {
            return .dark
        }
        return appearance.colorScheme
    }

    /// First-launch gate. Onboarding is the window's root until this flips,
    /// so the main tab hierarchy cannot paint behind a later modal presentation.
    @AppStorage(SettingsKey.onboardingCompleted)
    private var onboardingCompleted: Bool = SettingsDefaults.onboardingCompleted

    var body: some View {
        Group {
            if !onboardingCompleted {
                OnboardingScreen(onStart: { onboardingCompleted = true })
            } else {
                switch catalogPreparationState {
                case .preparing:
                    CatalogPreparationView(hasFailed: false, onRetry: retryCatalogPreparation)
                case .ready:
                    mainApp
                case .failed:
                    CatalogPreparationView(hasFailed: true, onRetry: retryCatalogPreparation)
                }
            }
        }
        .preferredColorScheme(windowScheme)
        .tint(Tint.primaryText)
        .environment(\.sessionAnalytics, appState.analytics)
        .environment(appState.pro)
        .environment(appState.cloudSync)
        // Attached above onboarding and catalog preparation so an action
        // delivered on a cold launch waits in the router instead of being lost.
        .modifier(ExternalActionHandlers(workout: appState.workout, router: router))
        .task(id: catalogPreparationAttempt) {
            await prepareCatalogIfNeeded()
        }
        .onChange(of: appState.cloudSync.restore) { _, restore in
            if let announcement = restore.completionAnnouncement {
                AccessibilityNotification.Announcement(announcement).post()
            }
        }
    }

    private var mainApp: some View {
        @Bindable var pro = appState.pro
        let workout = appState.workout

        return tabView
            // The one archive analytics feeder in the app. Its ModelActor
            // store resolves SwiftData changes before publishing values.
            .background(
                WorkoutInsightsFeeder(
                    appState: appState,
                    snapshotStore: analyticsSnapshotStore
                )
            )
            // One clock owns rest expiry while the workout is
            // minimized, since Today shows its pinned resume CTA and
            // every other tab shows the MiniBar — neither bar may own a
            // transition that has to fire exactly once.
            .background {
                if workout.activeSession != nil,
                   !workout.isDiscardPending,
                   !workout.isWorkoutExpanded
                {
                    RestExpiryClock(workout: workout)
                }
            }
            .tabViewBottomAccessory(isEnabled: miniBarSession(workout) != nil) {
                if let session = miniBarSession(workout) {
                    ActiveWorkoutMiniBar(session: session, onExpand: { workout.expandWorkout() })
                        .matchedTransitionSource(id: ActiveWorkoutTransitionSource.miniBar, in: workoutTransition)
                }
            }
            .saveErrorAlert(rootSaveError(workout))
            .reviewRequestPresenter()
            .overlay(alignment: .top) {
                if appState.storageFallbackActive {
                    StorageFallbackBanner()
                }
            }
            .onAppear { startMainApp(workout) }
            .modifier(AppScenePhaseEffects(
                workout: workout,
                remoteChangeRevision: appState.cloudSync.remoteChangeRevision,
                catalogReconciliationStore: catalogReconciliationStore,
                spotlightIndexStore: spotlightIndexStore
            ))
            .modifier(WorkoutPresentationModifier(
                workout: workout,
                displayLayout: displayLayout,
                hasHinge: hasHinge,
                transitionNamespace: workoutTransition,
                transitionSource: workoutTransitionSource
            ))
            .sheet(
                isPresented: $pro.isPaywallPresented,
                onDismiss: { appState.pro.paywallContext = .general }
            ) {
                PaywallSheet(pro: appState.pro)
            }
            .sheet(item: $appState.pendingSpotlightExercise) { item in
                NavigationStack {
                    ExerciseDetailScreen(item: item, onPickAndDismiss: nil)
                }
                .presentationDragIndicator(.visible)
            }
    }

    /// Wire the UI context, restore any in-flight workout (MiniBar), and
    /// attach the intent router so queued App Intent actions run. Catalog
    /// reconciliation has already committed through
    /// CatalogReconciliationStore.
    private func startMainApp(_ workout: WorkoutSessionController) {
        appState.storageFallbackActive = StorageHealth.shared.didFallbackToInMemory
        WidgetSnapshotWriter.configure(analytics: appState.analytics)
        WidgetSnapshotWriter.configure(
            snapshotStore: analyticsSnapshotStore
        )
        WidgetSnapshotWriter.removeRetiredKeys()
        #if DEBUG
            // Fixtures land in the store before the restore reads it.
            applyDebugLaunchRoute()
        #endif
        workout.connect(to: modelContext)
        AppearanceSideEffects.sync(appearance)
        router.attach()

        let catalogItemIDsToRemove = removedCatalogItemIDs
        removedCatalogItemIDs.removeAll()

        // This call only performs its cheap fingerprint check and
        // schedules the writer's existing coalesced publication.
        WidgetSnapshotWriter.writeAllIfStale(in: modelContext)
        SpotlightIndexer.scheduleLaunchMaintenance(
            removing: catalogItemIDsToRemove,
            store: spotlightIndexStore
        )
    }

    #if DEBUG
        private func applyDebugLaunchRoute() {
            let debugRoute = UITestSupport.route()
            let launchActions = DebugSeedCoordinator.seedLaunchFixtures(
                debugRoute.launchSteps,
                in: modelContext
            )
            for action in launchActions {
                router.perform(action)
            }
            if debugRoute.resetRequest != nil || !debugRoute.launchSteps.isEmpty {
                // A reset can replace history with the same count and
                // completion high-water mark. Reject any report the
                // feeder started from the pre-seed archive.
                appState.analytics.invalidate()
            }
            if let requestedTab = debugRoute.requestedTab {
                appState.selectedTab = requestedTab
            }
        }
    #endif

    /// Today shows its resume bar in place of the mini-bar, so the zoom
    /// starts from whichever control the selected tab shows.
    private var workoutTransitionSource: ActiveWorkoutTransitionSource {
        appState.selectedTab == .today ? .resumeBar : .miniBar
    }

    /// A root alert closes the workout sheet or cover to present, so the
    /// workout screen shows the controller's save errors while it is up and
    /// the root shows them otherwise, such as after a deferred discard.
    private func rootSaveError(_ workout: WorkoutSessionController) -> Binding<SaveErrorBox?> {
        Binding(
            get: {
                let isWorkoutScreenShown = workout.editingSession != nil
                    || (workout.activeSession != nil && workout.isWorkoutExpanded)
                return isWorkoutScreenShown ? nil : workout.lastSaveError
            },
            set: { workout.lastSaveError = $0 }
        )
    }

    private func prepareCatalogIfNeeded() async {
        guard catalogPreparationState != .ready else { return }

        do {
            let store = catalogReconciliationStore
            // The model actor serializes its context, but a direct await can
            // still execute its synchronous transaction on the calling thread.
            let result = try await Task.detached(priority: .userInitiated) {
                try await store.reconcile()
            }.value
            removedCatalogItemIDs = result.removedItemIDs
            catalogPreparationState = .ready
        } catch {
            AppDiagnostics.catalogReconciliationFailed(error: error)
            catalogPreparationState = .failed
        }
    }

    private func retryCatalogPreparation() {
        catalogPreparationState = .preparing
        catalogPreparationAttempt &+= 1
    }

    /// The session the accessory pill should render, if any. Today owns
    /// the active workout itself: its pinned CTA becomes "Resume
    /// Workout" so the screen never stacks a start bar, a pill, and the
    /// tab bar into three rows of chrome. Every other tab keeps the
    /// pill as its way back into the workout.
    private func miniBarSession(_ workout: WorkoutSessionController) -> WorkoutSession? {
        guard !workout.isDiscardPending, appState.selectedTab != .today else { return nil }
        return workout.activeSession
    }

    private var tabView: some View {
        TabView(selection: $appState.selectedTab) {
            Tab(AppTab.today.label,
                systemImage: AppTab.today.icon,
                value: AppTab.today)
            {
                NavigationStack(path: $todayPath) {
                    TodayScreen(appState: appState)
                        .navigationTitle("Today")
                        .navigationDestination(for: TodayScreen.Route.self) { route in
                            switch route {
                            case .templates:
                                TemplatesScreen(appState: appState)
                            }
                        }
                }
            }

            Tab(AppTab.history.label,
                systemImage: AppTab.history.icon,
                value: AppTab.history)
            {
                HistoryScreen(appState: appState)
            }

            Tab(AppTab.library.label,
                systemImage: AppTab.library.icon,
                value: AppTab.library)
            {
                LibraryScreen(appState: appState)
            }

            Tab(AppTab.insights.label,
                systemImage: AppTab.insights.icon,
                value: AppTab.insights)
            {
                NavigationStack {
                    InsightsScreen(appState: appState)
                        .navigationTitle("Insights")
                }
            }

            Tab(AppTab.me.label,
                systemImage: AppTab.me.icon,
                value: AppTab.me)
            {
                NavigationStack {
                    MeScreen(appState: appState)
                        .navigationTitle("Me")
                }
            }
        }
        .tabBarMinimizeBehavior(.onScrollDown)
        .readsAppDisplayLayout(into: $displayLayout)
        .readsDeviceHinge(into: $hasHinge)
        .environment(\.activeWorkoutTransitionNamespace, workoutTransition)
    }
}

// MARK: - Workout zoom source

/// The controls the expanded workout's zoom transition starts from.
enum ActiveWorkoutTransitionSource: Hashable {
    case miniBar
    case resumeBar
}

extension EnvironmentValues {
    /// The shell's namespace for the workout zoom. Nil outside the shell.
    @Entry var activeWorkoutTransitionNamespace: Namespace.ID? = nil
}

extension View {
    /// Marks this view as the start of the expanded workout's zoom.
    func activeWorkoutTransitionSource(_ source: ActiveWorkoutTransitionSource) -> some View {
        modifier(ActiveWorkoutTransitionSourceModifier(source: source))
    }
}

private struct ActiveWorkoutTransitionSourceModifier: ViewModifier {
    let source: ActiveWorkoutTransitionSource
    @Environment(\.activeWorkoutTransitionNamespace) private var namespace

    func body(content: Content) -> some View {
        if let namespace {
            content.matchedTransitionSource(id: source, in: namespace)
        } else {
            content
        }
    }
}

#if DEBUG
    #Preview {
        let configuration = ModelConfiguration(
            schema: VivobodyStore.schema,
            isStoredInMemoryOnly: true,
            cloudKitDatabase: .none
        )
        let container = try! ModelContainer(
            for: VivobodyStore.schema,
            configurations: [configuration]
        )
        AppRoot(previewContainer: container)
            .modelContainer(container)
            .preferredColorScheme(.dark)
    }
#endif
