//
//  WorkoutSessionController+ArchiveEditing.swift
//  vivobody
//
//  Opens, saves, finishes, and deletes archived workouts. Editing changes
//  the stored record directly, without live-workout side effects, and
//  refreshes everything derived from the archive once it ends.
//

import Foundation
import SwiftData

extension WorkoutSessionController {
    // MARK: - Archived workouts

    /// Open an archived workout in the workout screen. Live state left on the
    /// record is cleared and the pager starts at the first exercise.
    func beginEditing(_ session: WorkoutSession) {
        guard canEditArchivedWorkout, session.completedAt != nil else { return }
        session.resetTransientState()
        session.activeExerciseIndex = 0
        editingSession = session
        AppDiagnostics.sessionTransition(kind: "edit_begin", outcome: "success")
    }

    /// Persist an in-memory scrub value, for example before suspension.
    @discardableResult
    func saveEditingSessionChanges() -> Bool {
        guard let editingSession else { return false }
        return persistActiveSessionChanges(for: editingSession.id, event: .updated)
    }

    /// Close the editor after a final save, then refresh everything derived
    /// from the archive. On a save failure the editor stays open so the user
    /// can retry.
    func finishEditing() {
        guard let session = editingSession else { return }
        session.normalizeUntrackedResistance()
        session.resetTransientState()
        guard let context = modelContext ?? session.modelContext else {
            editingSession = nil
            return
        }
        do {
            try context.saveOrRollback()
        } catch {
            lastSaveError = SaveErrorBox(error, situation: .workout)
            AppDiagnostics.sessionTransitionFailed(kind: "edit_finish", error: error)
            return
        }
        editingSession = nil
        SessionSideEffects.handle(.edited, session: session, in: context)
        appState?.analytics.invalidate()
        AppDiagnostics.sessionTransition(kind: "edit_finish", outcome: "success")
    }

    /// Permanently removes an archived workout from History. The cascade
    /// takes its exercises and sets with it, and CloudKit mirrors each
    /// deleted record to the user's other devices. Throws the save error
    /// after rolling back, so the caller can surface it.
    func deleteArchivedSession(_ session: WorkoutSession) throws {
        guard session.completedAt != nil,
              session.id != activeSession?.id,
              let context = modelContext ?? session.modelContext
        else { return }
        context.delete(session)
        do {
            try context.saveOrRollback()
        } catch {
            AppDiagnostics.sessionTransitionFailed(kind: "delete_archived", error: error)
            throw error
        }
        SessionSideEffects.handle(.deleted, session: session, in: context)
        appState?.analytics.invalidate()
        AppDiagnostics.sessionTransition(kind: "delete_archived", outcome: "success")
    }
}
