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
//  Spotlight taps are parsed by IncomingActionParser; App Intents (widgets,
//  controls, Siri) arrive through AppIntentRouter, which AppRoot attaches once
//  the active workout is restored.
//

import CoreSpotlight
import Intents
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
    @State private var workoutPresentation = ActiveWorkoutPresentationLatch()
    @State private var editingPresentation = ActiveWorkoutPresentationLatch()
    @State private var remoteChangeRefresh: Task<Void, Never>?
    @Namespace private var workoutTransition
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase

    /// The user's light/dark/system choice. Drives the whole window's
    /// color scheme (system resolving to nil so the OS decides).
    /// Applied at the top of the view tree so the navigation bar's
    /// large titles and the status bar recolor with it.
    @AppStorage(SettingsKey.appearance)
    private var appearanceRaw: String = SettingsDefaults.appearance

    private var appearance: AppAppearance {
        AppAppearance(rawValue: appearanceRaw) ?? .system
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
        .preferredColorScheme(appearance.colorScheme)
        .tint(Tint.primaryText)
        .environment(\.sessionAnalytics, appState.analytics)
        .environment(appState.pro)
        .environment(appState.cloudSync)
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
        @Bindable var workout = appState.workout
        @Bindable var pro = appState.pro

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
                    RestExpiryTicker(workout: workout)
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
            .onAppear {
                // Wire the UI context, restore any in-flight workout (MiniBar),
                // and attach the intent router so queued App Intent actions
                // run. Catalog reconciliation has already committed through
                // CatalogReconciliationStore.
                appState.storageFallbackActive = StorageHealth.shared.didFallbackToInMemory
                WidgetSnapshotWriter.configure(analytics: appState.analytics)
                WidgetSnapshotWriter.configure(
                    snapshotStore: analyticsSnapshotStore
                )
                WidgetSnapshotWriter.removeRetiredKeys()
                if workout.modelContext == nil {
                    workout.modelContext = modelContext
                }
                #if DEBUG
                    let debugRoute = UITestSupport.route()
                #endif
                #if DEBUG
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
                #endif
                workout.restoreActiveWorkoutIfNeeded()
                // Changes can arrive during onboarding or catalog preparation,
                // before this view observes the revision.
                if appState.cloudSync.remoteChangeRevision > 0 {
                    scheduleRemoteChangeRefresh()
                }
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
            .onChange(of: scenePhase) { oldPhase, phase in
                if phase == .active {
                    WidgetSnapshotWriter.writeAllIfStale(in: modelContext)
                    RestNotificationController.cancelPending()
                } else if oldPhase == .active, workout.activeSession != nil {
                    // Force the latest in-memory scrub value to disk and
                    // publish Live Activity state before suspension.
                    workout.saveActiveSessionChanges()
                    RestNotificationController.scheduleIfResting(for: workout.activeSession)
                } else if oldPhase == .active, workout.editingSession != nil {
                    workout.saveEditingSessionChanges()
                }
            }
            .onChange(of: appState.cloudSync.remoteChangeRevision) { _, _ in
                scheduleRemoteChangeRefresh()
            }
            .onOpenURL { url in
                if let action = IncomingActionParser.from(url: url) {
                    workout.handle(action)
                }
            }
            .userActivity(
                ContinueWorkoutActivity.activityType,
                isActive: workout.activeSession != nil
            ) { activity in
                guard let session = workout.activeSession else { return }
                activity.title = ContinueWorkoutActivity.title(for: session)
                activity.suggestedInvocationPhrase = "Continue my workout"
                activity.isEligibleForHandoff = true
                activity.isEligibleForSearch = false
                activity.isEligibleForPrediction = true
                activity.isEligibleForPublicIndexing = false
                activity.requiredUserInfoKeys = Set([ContinueWorkoutActivity.sessionIDKey])
                activity.userInfo = ContinueWorkoutActivity.userInfo(for: session)
                activity.persistentIdentifier = session.id.uuidString
                activity.targetContentIdentifier = session.id.uuidString
            }
            .onContinueUserActivity(ContinueWorkoutActivity.activityType) { activity in
                if workout.modelContext == nil {
                    workout.modelContext = modelContext
                }
                if let action = IncomingActionParser.fromContinueActivity(activity) {
                    workout.handle(action)
                }
            }
            .onContinueUserActivity(CSSearchableItemActionType) { activity in
                if workout.modelContext == nil {
                    workout.modelContext = modelContext
                }
                if let action = IncomingActionParser.fromSpotlightActivity(activity) {
                    workout.handle(action)
                }
            }
            .onChange(of: workout.isWorkoutExpanded, initial: true) { _, isExpanded in
                workoutPresentation.update(
                    isExpanded: isExpanded,
                    layout: displayLayout,
                    hasHinge: hasHinge
                )
            }
            .sheet(
                isPresented: workoutExpansion(workout, presentedAs: .sheet),
                onDismiss: { workout.finalizePendingDiscard() }
            ) {
                if let session = workout.activeSession {
                    activeWorkoutScreen(session, workout: workout, onMinimize: nil)
                        .environment(
                            \.appDisplayLayout,
                            ActiveWorkoutPresentation.sheet.contentLayout(for: displayLayout)
                        )
                        .presentationDetents([.large])
                        // The PR moment is accessibility-modal as well as visual:
                        // remove the system grabber so it cannot become a second
                        // VoiceOver dismissal target while the celebration owns
                        // the sheet. Resting workouts remain minimizable.
                        .presentationDragIndicator(
                            session.pendingPRValue == nil ? .visible : .hidden
                        )
                }
            }
            .fullScreenCover(
                isPresented: workoutExpansion(workout, presentedAs: .cover),
                onDismiss: { workout.finalizePendingDiscard() }
            ) {
                if let session = workout.activeSession {
                    activeWorkoutScreen(
                        session,
                        workout: workout,
                        onMinimize: { workout.minimizeWorkout() }
                    )
                    .environment(
                        \.appDisplayLayout,
                        ActiveWorkoutPresentation.cover.contentLayout(for: displayLayout)
                    )
                    .navigationTransition(
                        .zoom(sourceID: workoutTransitionSource, in: workoutTransition)
                    )
                }
            }
            .onChange(of: workout.editingSession?.id, initial: true) { _, id in
                editingPresentation.update(
                    isExpanded: id != nil,
                    layout: displayLayout,
                    hasHinge: hasHinge
                )
            }
            .sheet(isPresented: editingExpansion(workout, presentedAs: .sheet)) {
                if let session = workout.editingSession {
                    editingWorkoutScreen(session, workout: workout)
                        .environment(
                            \.appDisplayLayout,
                            ActiveWorkoutPresentation.sheet.contentLayout(for: displayLayout)
                        )
                        .presentationDetents([.large])
                        .presentationDragIndicator(.visible)
                }
            }
            .fullScreenCover(isPresented: editingExpansion(workout, presentedAs: .cover)) {
                if let session = workout.editingSession {
                    editingWorkoutScreen(session, workout: workout)
                        .environment(
                            \.appDisplayLayout,
                            ActiveWorkoutPresentation.cover.contentLayout(for: displayLayout)
                        )
                }
            }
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

    /// Presented only while the workout is expanded in the latched
    /// presentation. Dismissal by gesture minimizes the workout.
    private func workoutExpansion(
        _ workout: WorkoutSessionController,
        presentedAs presentation: ActiveWorkoutPresentation
    ) -> Binding<Bool> {
        Binding(
            get: {
                workout.isWorkoutExpanded
                    && workoutPresentation.presentation(
                        for: displayLayout,
                        hasHinge: hasHinge
                    ) == presentation
            },
            set: { isPresented in
                if !isPresented {
                    workout.isWorkoutExpanded = false
                }
            }
        )
    }

    /// Presented while an archived workout is open for editing. A swipe-down
    /// finishes the edit, since every change is already saved.
    private func editingExpansion(
        _ workout: WorkoutSessionController,
        presentedAs presentation: ActiveWorkoutPresentation
    ) -> Binding<Bool> {
        Binding(
            get: {
                workout.editingSession != nil
                    && editingPresentation.presentation(
                        for: displayLayout,
                        hasHinge: hasHinge
                    ) == presentation
            },
            set: { isPresented in
                if !isPresented {
                    workout.finishEditing()
                }
            }
        )
    }

    /// Today shows its resume bar in place of the mini-bar, so the zoom
    /// starts from whichever control the selected tab shows.
    private var workoutTransitionSource: ActiveWorkoutTransitionSource {
        appState.selectedTab == .today ? .resumeBar : .miniBar
    }

    private func activeWorkoutScreen(
        _ session: WorkoutSession,
        workout: WorkoutSessionController,
        onMinimize: (() -> Void)?
    ) -> some View {
        workoutScreen(
            session,
            workout: workout,
            isEditingArchive: false,
            onDismiss: { workout.dismissActiveWorkout() },
            onDiscard: { workout.discardActiveWorkout() },
            onMinimize: onMinimize
        )
    }

    private func editingWorkoutScreen(
        _ session: WorkoutSession,
        workout: WorkoutSessionController
    ) -> some View {
        workoutScreen(
            session,
            workout: workout,
            isEditingArchive: true,
            onDismiss: { workout.finishEditing() },
            onDiscard: nil,
            onMinimize: nil
        )
    }

    private func workoutScreen(
        _ session: WorkoutSession,
        workout: WorkoutSessionController,
        isEditingArchive: Bool,
        onDismiss: @escaping () -> Void,
        onDiscard: (() -> Void)?,
        onMinimize: (() -> Void)?
    ) -> some View {
        ActiveWorkoutScreen(
            session: session,
            isEditingArchive: isEditingArchive,
            onDismiss: onDismiss,
            onDiscard: onDiscard,
            onMinimize: onMinimize,
            onSessionUpdate: {
                workout.saveActiveSessionChanges(for: session.id)
            },
            onScrubEnded: {
                workout.saveSettledScrub(for: session.id)
            },
            onCompleteSet: { request, performMutation in
                workout.completeActiveSet(
                    request,
                    performMutation: performMutation
                )
            },
            onReplaceExercise: { exerciseID, item in
                let result = workout.replacePendingExercise(
                    sessionID: session.id,
                    exerciseID: exerciseID,
                    with: item
                )
                let error: SaveErrorBox?
                if result == .saveFailed {
                    error = workout.lastSaveError
                    workout.lastSaveError = nil
                } else {
                    error = nil
                }
                return ExerciseSubstitutionCommit(
                    result: result,
                    saveError: error
                )
            },
            onRemoveExercise: { exerciseID in
                workout.removeExercise(
                    sessionID: session.id,
                    exerciseID: exerciseID
                )
            },
            onMarkSetNotDone: { exerciseID, setID in
                workout.markSetNotDone(
                    sessionID: session.id,
                    exerciseID: exerciseID,
                    setID: setID
                )
            }
        )
        .saveErrorAlert(Bindable(workout).lastSaveError)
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

    /// Imports arrive in batches, so the refresh waits for a quiet moment.
    private func scheduleRemoteChangeRefresh() {
        remoteChangeRefresh?.cancel()
        remoteChangeRefresh = Task {
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            await refreshAfterRemoteChange()
        }
    }

    /// Another device's catalog seed, deletions, templates, and workouts can
    /// all arrive in one import, so everything derived from the store is
    /// rebuilt. Insights refreshes through WorkoutInsightsFeeder.
    private func refreshAfterRemoteChange() async {
        let store = catalogReconciliationStore
        var removedItemIDs: [UUID] = []
        do {
            removedItemIDs = try await Task.detached(priority: .utility) {
                try await store.collapseSyncedDuplicates()
            }.value
        } catch {
            AppDiagnostics.catalogSyncMergeFailed(error: error)
        }
        guard !Task.isCancelled else { return }
        WidgetSnapshotWriter.writeAll(in: modelContext)
        SpotlightIndexer.scheduleFullRefresh(
            removing: removedItemIDs,
            store: spotlightIndexStore
        )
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
                NavigationStack {
                    TodayScreen(appState: appState)
                        .navigationTitle("Today")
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

// MARK: - Rest expiry clock

/// Sleeps until the current rest deadline, then asks the controller to end
/// the rest. Mounted zero-size in the shell so expiry fires behind whichever
/// bottom bar the selected tab happens to show. An extended rest changes the
/// deadline, which restarts the task.
private struct RestExpiryTicker: View {
    let workout: WorkoutSessionController

    var body: some View {
        let deadline = workout.activeSession?.restDeadline
        Color.clear
            .frame(width: 0, height: 0)
            .task(id: deadline) {
                guard let deadline else { return }
                // Loop because a sleep can return slightly before the
                // deadline, and the task would not run again for this id.
                while !Task.isCancelled {
                    let remaining = deadline.timeIntervalSinceNow
                    if remaining <= 0 {
                        workout.endExpiredRestIfNeeded()
                        return
                    }
                    try? await Task.sleep(for: .seconds(remaining))
                }
            }
            .accessibilityHidden(true)
    }
}

// MARK: - Storage fallback banner

/// Shown when the on-disk store couldn't be opened and the app is
/// running in-memory. The user needs to know nothing is being saved.
private struct StorageFallbackBanner: View {
    var body: some View {
        HStack(spacing: Space.sm) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(Tint.danger)
            Text("Your data couldn't be opened. Nothing is being saved.")
                .font(Typography.caption)
                .foregroundStyle(Ink.primary)
        }
        .padding(.horizontal, Space.lg)
        .padding(.vertical, Space.sm)
        .frame(maxWidth: .infinity)
        .background(Tint.danger.opacity(0.12))
        .padding(.top, 4)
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
