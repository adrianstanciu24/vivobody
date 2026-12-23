//
//  vivobodyApp.swift
//  vivobody
//
//  App entry point. Creates the canonical SwiftData container with its
//  recoverable in-memory fallback, the process-wide AppState and
//  AppIntentRouter, registers App Intent dependencies, then installs AppRoot
//  into the main scene.
//

import AppIntents
import SwiftData
import SwiftUI
import VivoKit

@main
struct VivobodyApp: App {
    private struct Dependencies {
        let container: ModelContainer
        let analyticsSnapshotStore: AnalyticsSnapshotStore
        let catalogReconciliationStore: CatalogReconciliationStore
        let spotlightIndexStore: SpotlightIndexStore
        /// Created here rather than in AppRoot so an intent that launches the
        /// app in the background reaches the same state a later scene shows.
        let appState: AppState
        let router: AppIntentRouter

        init(container: ModelContainer, mirrorsToICloud: Bool, appState: AppState) {
            self.container = container
            analyticsSnapshotStore = AnalyticsSnapshotStore(modelContainer: container)
            catalogReconciliationStore = CatalogReconciliationStore(modelContainer: container)
            spotlightIndexStore = SpotlightIndexStore(modelContainer: container)
            self.appState = appState
            router = AppIntentRouter(appState: appState, container: container)
            appState.cloudSync.start(
                isMirroring: mirrorsToICloud,
                archivedWorkoutCount: { [container] in
                    let archived = FetchDescriptor<WorkoutSession>(
                        predicate: #Predicate { $0.completedAt != nil }
                    )
                    return (try? container.mainContext.fetchCount(archived)) ?? 0
                }
            )
            if mirrorsToICloud {
                PreferenceCloudSync.start(onRemoteChange: { [cloudSync = appState.cloudSync] in
                    cloudSync.noteRemoteChange()
                })
            }
        }
    }

    /// The SwiftData container. Holds every archived workout. The
    /// schema declares all @Model classes; cascade-delete
    /// relationships keep exercises and sets bound to their session.
    ///
    /// SchemaV1 and SchemaV2 are frozen persistence contracts. Future model changes
    /// add a version and migration stage instead of replacing stored history.
    ///
    /// Nil only when both the on-disk store and the in-memory fallback
    /// fail — in that case `body` presents a recovery view instead of
    /// crashing.
    private let dependencies: Dependencies? = {
        let appState = AppState()
        if UIApplication.shared.applicationState != .background {
            appState.todaySculpture.prepare()
        }
        do {
            let mirrorsToICloud = VivobodyStore.mirrorsToICloud
            let container = try VivobodyStore.makeContainer(
                named: "vivobody",
                isStoredInMemoryOnly: false,
                mirrorsToICloud: mirrorsToICloud
            )
            return Dependencies(container: container, mirrorsToICloud: mirrorsToICloud, appState: appState)
        } catch {
            AppDiagnostics.storageFallbackAttempt(error: error)
            // A CloudKit setup failure must not hide the user's on-disk
            // history behind an empty in-memory store.
            if VivobodyStore.mirrorsToICloud,
               let container = try? VivobodyStore.makeContainer(
                   named: "vivobody",
                   isStoredInMemoryOnly: false
               )
            {
                AppDiagnostics.storageOpenedWithoutICloud()
                return Dependencies(container: container, mirrorsToICloud: false, appState: appState)
            }
            // A failed on-disk store open must not crash every launch.
            // Fall back to an in-memory store so the app stays usable;
            // the original store is left untouched on disk for recovery.
            StorageHealth.shared.didFallbackToInMemory = true
            CatalogLaunchReconciler.invalidate()
            do {
                let memory = try VivobodyStore.makeContainer(
                    named: "vivobody-fallback",
                    isStoredInMemoryOnly: true
                )
                AppDiagnostics.storageFallbackSucceeded()
                return Dependencies(container: memory, mirrorsToICloud: false, appState: appState)
            } catch {
                AppDiagnostics.storageUnavailable(error: error)
            }
            // Even the in-memory fallback failed — return nil so the
            // app can show a recovery view instead of crash-to-black.
            return nil
        }
    }()

    init() {
        #if DEBUG
            DebugLibraryThumbnailBaker.bakeIfRequested()
            DebugWidgetArtBaker.bakeIfRequested()
            let resetRequest = UITestSupport.route().resetRequest
            // Reset launches define their own onboarding state; a previous
            // run's completed flag must not pin a unit into the fixture.
            if resetRequest == nil {
                LegacySettingsMigration.pinPreviousWeightUnitDefault()
            }
            // AppRoot reads this default while it initializes. Store mutation
            // belongs to DebugLaunchRoot's explicit bootstrap phase instead of
            // blocking the application initializer and its first frame.
            DebugStoreResetter.prepareDefaults(ifRequested: resetRequest)
        #else
            LegacySettingsMigration.pinPreviousWeightUnitDefault()
        #endif
        LegacySettingsMigration.removeRetiredAppearance()
        registerIntentDependencies()
    }

    /// Every intent that reads a dependency runs in this process, so each one
    /// must be registered here before the system can call `perform()`.
    private func registerIntentDependencies() {
        let manager = AppDependencyManager.shared
        guard let dependencies else {
            // Storage failed entirely. A missing dependency crashes the
            // intent, so register an inert router that drops every action;
            // the scene shows StorageRecoveryView instead.
            let router = AppIntentRouter(appState: AppState(), container: nil)
            let actions = router.workoutIntentActions
            manager.add(dependency: actions)
            manager.add(dependency: router)
            return
        }
        let router = dependencies.router
        let actions = router.workoutIntentActions
        manager.add(dependency: actions)
        manager.add(dependency: router)
    }

    var body: some Scene {
        WindowGroup {
            if let dependencies {
                #if DEBUG
                    DebugLaunchRoot(
                        analyticsSnapshotStore: dependencies.analyticsSnapshotStore,
                        catalogReconciliationStore: dependencies.catalogReconciliationStore,
                        spotlightIndexStore: dependencies.spotlightIndexStore,
                        appState: dependencies.appState,
                        router: dependencies.router
                    )
                    .modelContainer(dependencies.container)
                #else
                    AppRoot(
                        analyticsSnapshotStore: dependencies.analyticsSnapshotStore,
                        catalogReconciliationStore: dependencies.catalogReconciliationStore,
                        spotlightIndexStore: dependencies.spotlightIndexStore,
                        appState: dependencies.appState,
                        router: dependencies.router
                    )
                    .modelContainer(dependencies.container)
                #endif
            } else {
                StorageRecoveryView()
            }
        }
    }
}

#if DEBUG
    /// Keeps deterministic reset and manual-fixture work out of App.init and
    /// completes it before any tappable product surface is mounted. Explicit
    /// heavy fixtures can delay this bootstrap state, but can never starve an
    /// already-visible onboarding or tab interaction.
    private struct DebugLaunchRoot: View {
        let analyticsSnapshotStore: AnalyticsSnapshotStore
        let catalogReconciliationStore: CatalogReconciliationStore
        let spotlightIndexStore: SpotlightIndexStore
        let appState: AppState
        let router: AppIntentRouter

        @Environment(\.modelContext) private var modelContext
        @State private var isPrepared: Bool

        private let route: UITestRoute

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
            self.appState = appState
            self.router = router
            let route = UITestSupport.route()
            self.route = route
            _isPrepared = State(initialValue: route.resetRequest == nil && route.manualFixture == nil)
        }

        var body: some View {
            Group {
                if isPrepared {
                    AppRoot(
                        analyticsSnapshotStore: analyticsSnapshotStore,
                        catalogReconciliationStore: catalogReconciliationStore,
                        spotlightIndexStore: spotlightIndexStore,
                        appState: appState,
                        router: router
                    )
                } else {
                    Surface.background.ignoresSafeArea()
                }
            }
            .task {
                guard !isPrepared else { return }
                // Let the lightweight bootstrap state reach the compositor
                // before deterministic fixture work begins.
                await Task.yield()
                DebugStoreResetter.reset(
                    ifRequested: route.resetRequest,
                    in: modelContext
                )
                DebugSeedCoordinator.seedManualFixture(
                    route.manualFixture,
                    in: modelContext
                )
                isPrepared = true
            }
        }
    }
#endif

// MARK: - Recovery view

/// Shown when both the on-disk store and the in-memory fallback fail
/// to initialize. Gives the user a clear explanation and a relaunch
/// button instead of a crash-to-black screen.
private struct StorageRecoveryView: View {
    var body: some View {
        VStack(spacing: 24) {
            Image(systemName: "externaldrive.fill.badge.exclamationmark")
                .font(.system(size: 56))
                .foregroundStyle(.red)

            VStack(spacing: 8) {
                Text("Storage couldn't be opened")
                    .font(.title2.bold())
                Text("Vivobody couldn't access its data store. Try restarting the app. If the problem persists, reinstalling may be necessary.")
                    .font(.body)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
            }

            Button {
                if let url = URL(string: "vivobody://") {
                    UIApplication.shared.open(url)
                }
            } label: {
                Text("Relaunch")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 44)
            }
            .buttonStyle(.borderedProminent)
            .padding(.horizontal, 40)
        }
        .padding(40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemBackground))
    }
}
