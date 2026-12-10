//
//  AppScenePhaseEffects.swift
//  vivobody
//
//  Side effects the shell runs when the scene changes phase or CloudKit
//  imports changes: widget refreshes, rest notifications, a final save of
//  the open workout before suspension, and the rebuild of store-derived
//  state after a remote import.
//

import SwiftData
import SwiftUI

struct AppScenePhaseEffects: ViewModifier {
    let workout: WorkoutSessionController
    let remoteChangeRevision: Int
    let catalogReconciliationStore: CatalogReconciliationStore
    let spotlightIndexStore: SpotlightIndexStore

    @State private var remoteChangeRefresh: Task<Void, Never>?
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        content
            .onAppear {
                // Changes can arrive during onboarding or catalog preparation,
                // before this view observes the revision.
                if remoteChangeRevision > 0 {
                    scheduleRemoteChangeRefresh()
                }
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
            .onChange(of: remoteChangeRevision) { _, _ in
                scheduleRemoteChangeRefresh()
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
}
