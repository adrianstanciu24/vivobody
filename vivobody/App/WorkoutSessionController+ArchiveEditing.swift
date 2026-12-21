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

    var resetBlocker: String? {
        guard let appState, modelContext != nil, !appState.storageFallbackActive else {
            return "Reopen Vivobody with your usual storage before resetting."
        }
        guard canEditArchivedWorkout else { return "Finish or discard the current workout before resetting." }
        guard !appState.cloudSync.restore.isVisible else { return "Wait for iCloud restore to finish before resetting." }
        return nil
    }

    func resetAllData() throws {
        guard resetBlocker == nil, let context = modelContext, let appState else {
            throw HistorySaveError.unavailable
        }
        let workouts = try context.fetch(FetchDescriptor<WorkoutSession>())
        guard workouts.allSatisfy({ $0.completedAt != nil }) else { throw HistorySaveError.unavailable }
        let templates = try context.fetch(FetchDescriptor<WorkoutTemplate>())
        let weights = try context.fetch(FetchDescriptor<BodyWeightEntry>())

        // The catalog reset commits the entire graph once. Don't clear preferences
        // or published snapshots until that transaction has succeeded.
        do {
            for workout in workouts {
                context.delete(workout)
            }
            for template in templates {
                context.delete(template)
            }
            for entry in weights {
                context.delete(entry)
            }
            try CatalogMutationBoundary(context: context).resetToDefaults()
        } catch {
            context.rollback()
            throw error
        }

        PreferenceCloudSync.resetPreferences()
        appState.pendingSpotlightExercise = nil
        appState.analyticsArchiveHasSessions = false
        appState.analytics.clearArchive()
        SessionSideEffects.clearAfterReset()
        appState.selectedTab = .today
        UserDefaults.standard.resetOnboarding()
    }

    func saveHistoryWorkout(
        _ existing: WorkoutSession?,
        startedAt: Date,
        completedAt: Date,
        name: String,
        exercises: [Exercise]
    ) throws -> WorkoutSession {
        guard let context = modelContext, canEditArchivedWorkout,
              startedAt < completedAt, completedAt <= .now
        else { throw HistorySaveError.unavailable }

        let session: WorkoutSession
        if let existing {
            guard existing.modelContext === context, existing.completedAt != nil, !existing.isDeleted
            else { throw HistorySaveError.unavailable }
            session = existing
        } else {
            guard !exercises.isEmpty, exercises.allSatisfy({ !$0.sets.isEmpty && $0.sets.allSatisfy(\.isCompleted) })
            else { throw HistorySaveError.unavailable }
            session = WorkoutSession(exercises: exercises, startedAt: startedAt)
            session.routineName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        let calendar = Calendar.current
        if existing == nil || !calendar.isDate(session.startedAt, inSameDayAs: startedAt) {
            let end = calendar.dateInterval(of: .day, for: startedAt)?.end ?? startedAt
            var weights = FetchDescriptor<BodyWeightEntry>(
                predicate: #Predicate { $0.date < end && $0.weight > 0 },
                sortBy: [SortDescriptor(\.date, order: .reverse)]
            )
            weights.fetchLimit = 1
            session.bodyweightAtStart = try context.fetch(weights).first?.weight ?? ExerciseLoad.unknownBodyweight
        }
        session.startedAt = startedAt
        session.completedAt = completedAt
        if existing == nil {
            context.insert(session)
        }
        try context.saveOrRollback()
        SessionSideEffects.handle(.edited, session: session, in: context)
        appState?.analytics.invalidate()
        return session
    }

    private enum HistorySaveError: Error {
        case unavailable
    }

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
