//
//  WorkoutSessionController+DraftEditing.swift
//  vivobody
//
//  Saves and structural edits to the workout open in the workout screen:
//  the active draft or an archived workout being edited. Semantic changes
//  save immediately, pending-exercise replacement is atomic, and scrubber
//  detents stay in memory until the gesture, coast, or scene ends.
//

import Foundation
import SwiftData

extension WorkoutSessionController {
    // MARK: - Active draft persistence

    /// Immediate path for semantic workout changes such as completion,
    /// rest edits, page changes, and scene deactivation.
    @discardableResult
    func saveActiveSessionChanges(for sessionID: UUID? = nil) -> Bool {
        guard let expectedSessionID = sessionID ?? activeSession?.id else { return false }
        return persistActiveSessionChanges(
            for: expectedSessionID,
            event: .updated
        )
    }

    /// Commit the final in-memory value once a scrub and any coast settle.
    /// Live Activity presentation is debounced independently from this save.
    @discardableResult
    func saveSettledScrub(for sessionID: UUID) -> Bool {
        persistActiveSessionChanges(for: sessionID, event: .scrubSettled)
    }

    /// The workout the screen may change: the active draft, or the archived
    /// workout being edited.
    func mutableSession(_ sessionID: UUID) -> WorkoutSession? {
        if pendingDiscardSession == nil, let activeSession,
           activeSession.id == sessionID, activeSession.completedAt == nil
        {
            return activeSession
        }
        if let editingSession, editingSession.id == sessionID {
            return editingSession
        }
        return nil
    }

    func isEditing(_ session: WorkoutSession) -> Bool {
        editingSession?.id == session.id
    }

    @discardableResult
    func persistActiveSessionChanges(
        for sessionID: UUID,
        event: SessionEvent
    ) -> Bool {
        guard let session = mutableSession(sessionID),
              let context = modelContext
        else { return false }

        session.normalizeUntrackedResistance()
        do {
            #if DEBUG
                if UITestSupport.failsWorkoutAutosave() {
                    context.rollback()
                    throw DebugInjectedSaveFailure()
                }
            #endif
            try context.saveOrRollback()
            // History, widgets, and analytics refresh once, when editing ends.
            if !isEditing(session) {
                SessionSideEffects.handle(event, session: session, in: context)
            }
            return true
        } catch {
            lastSaveError = SaveErrorBox(error, situation: .workout)
            return false
        }
    }

    /// Replace a pending row atomically, retaining only its structural session placement.
    @discardableResult
    func replacePendingExercise(
        sessionID: UUID,
        exerciseID: UUID,
        with item: ExerciseCatalogItem
    ) -> ExerciseReplacementResult {
        guard let session = mutableSession(sessionID)
        else { return .blocked(.staleSession) }
        guard let context = modelContext else { return .blocked(.persistenceUnavailable) }
        guard let sourceIndex = session.exercises.firstIndex(where: { $0.id == exerciseID })
        else { return .blocked(.exerciseNotFound) }

        let source = session.exercises[sourceIndex]
        guard !source.sets.contains(where: \.isCompleted) else {
            return .blocked(.exerciseAlreadyStarted)
        }

        let activeExerciseIndex = session.activeExerciseIndex
        let history = resolvedExerciseHistory()?[item.historyKey]
        let liveSetCount = source.orderedSets.count
        let requestedSetCount = liveSetCount > 0 ? liveSetCount : source.plannedSets
        let replacement = Exercise.replacement(
            from: item,
            history: history,
            requestedSetCount: requestedSetCount,
            sortOrder: source.sortOrder
        )
        replacement.supersetID = source.supersetID
        session.exercises.remove(at: sourceIndex)
        session.exercises.append(replacement)
        session.activeExerciseIndex = activeExerciseIndex
        context.delete(source)

        guard persistActiveSessionChanges(for: sessionID, event: .updated) else {
            session.exercises.removeAll { $0.id == replacement.id }
            session.exercises.append(source)
            session.activeExerciseIndex = activeExerciseIndex
            context.rollback()
            return .saveFailed
        }
        return .replaced(newExerciseID: replacement.id)
    }

    /// Remove one exercise from the active draft. Later rows close the
    /// gap, a superset left with a single member dissolves, and the pager
    /// index follows the card the user was reading.
    @discardableResult
    func removeExercise(sessionID: UUID, exerciseID: UUID) -> Bool {
        guard let session = mutableSession(sessionID),
              let context = modelContext,
              let index = session.orderedExercises.firstIndex(where: { $0.id == exerciseID })
        else { return false }

        let removed = session.orderedExercises[index]
        session.exercises.removeAll { $0.id == exerciseID }
        let remaining = session.orderedExercises
        for (i, exercise) in remaining.enumerated() {
            exercise.sortOrder = i
        }
        SupersetGrouping.normalize(remaining)

        if session.activeExerciseIndex > index {
            session.activeExerciseIndex -= 1
        }
        if session.activeExerciseIndex >= remaining.count {
            session.activeExerciseIndex = max(remaining.count - 1, 0)
        }
        context.delete(removed)
        return persistActiveSessionChanges(for: sessionID, event: .updated)
    }

    /// Un-complete one logged set without deleting it. Its values and the
    /// exercise's planned set count stay as they are.
    @discardableResult
    func markSetNotDone(sessionID: UUID, exerciseID: UUID, setID: UUID) -> Bool {
        guard let session = mutableSession(sessionID),
              let context = modelContext,
              let exercise = session.exercises.first(where: { $0.id == exerciseID }),
              let set = exercise.sets.first(where: { $0.id == setID }),
              set.isCompleted
        else { return false }

        let wasResting = session.isResting
        let restStartedAt = session.restStartedAt
        let restEndsAt = session.restEndsAt
        session.markSetNotDone(set)

        guard persistActiveSessionChanges(for: sessionID, event: .updated) else {
            // Loaded instances can keep mutated values after a failed save,
            // so restore them before clearing the restoration writes.
            set.isCompleted = true
            session.isResting = wasResting
            session.restStartedAt = restStartedAt
            session.restEndsAt = restEndsAt
            context.rollback()
            return false
        }
        return true
    }
}
