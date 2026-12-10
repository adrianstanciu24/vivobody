//
//  WorkoutSessionController.swift
//  vivobody
//
//  Owns the active workout session's lifecycle: start, restore,
//  discard, archive, minimize / expand. Extracted from AppState so
//  AppState can shrink to shell-only concerns (tab selection,
//  Spotlight presentation). Every side-effect fan-out (LiveActivity,
//  widgets, notifications) routes through
//  SessionSideEffects so adding a future subscriber is one line.
//
//  Also owns active-draft persistence boundaries: semantic interactions save
//  immediately, set completion and pending-exercise replacement are atomic,
//  and scrubber detents remain in memory until the gesture, coast, or scene
//  ends.
//

import SwiftData
import SwiftUI
import UIKit

@MainActor
@Observable
final class WorkoutSessionController {
    /// The currently-active workout session, if any. Stored as a
    /// SwiftData draft (`completedAt == nil`) from the moment it starts
    /// so progress can be restored after a crash, force quit, or OS
    /// reclaim. When non-nil the MiniBar appears in the tab bar's
    /// bottom-accessory slot.
    var activeSession: WorkoutSession?

    /// A discard requested from the expanded workout. The draft stays
    /// alive until the sheet's dismissal animation finishes so
    /// SwiftData's cascade delete cannot clear the visible exercise
    /// hierarchy and briefly reveal an empty workout.
    private var pendingDiscardSession: WorkoutSession?

    /// Lets AppRoot suppress the MiniBar while the retained draft is
    /// only waiting for the workout sheet to finish dismissing.
    var isDiscardPending: Bool {
        pendingDiscardSession != nil
    }

    /// Whether the ActiveWorkoutScreen is presented as a sheet.
    /// False = workout is "minimized" to the MiniBar pill. Independent
    /// of `activeSession` lifetime: a session can exist while expanded
    /// OR minimized; archive and discard paths end the session.
    var isWorkoutExpanded: Bool = false

    /// An archived workout open in the workout screen for changes. It keeps
    /// its `completedAt`, so it stays in History and its duration is fixed;
    /// each change saves straight to the record without live-workout side
    /// effects. Never set while `activeSession` exists.
    var editingSession: WorkoutSession?

    /// Whether History may open an archived workout for editing. One
    /// workout screen is presented at a time, so an active workout blocks it.
    var canEditArchivedWorkout: Bool {
        activeSession == nil && pendingDiscardSession == nil && editingSession == nil
    }

    /// Surfaces a save failure so AppRoot can present the standard
    /// alert. Non-nil while an error is pending.
    var lastSaveError: SaveErrorBox? = nil

    /// Lazily-assigned reference to the SwiftData write context.
    /// AppRoot wires this on first appear, or AppIntentRouter wires the
    /// same main context when a background intent arrives before any
    /// scene connects; mutations to history go through here. Held as an
    /// opt-in so previews that don't supply a context still build and
    /// render.
    var modelContext: ModelContext?

    /// Weak back-reference to AppState for tab navigation and
    /// Spotlight presentation. Set by AppRoot after both objects
    /// are created.
    weak var appState: AppState?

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
    private func persistActiveSessionChanges(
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

    // MARK: - Rest expiry

    /// End a rest interval whose deadline has passed. The shell drives
    /// this from a single one-second clock while the workout is
    /// minimized, because which bottom bar is on screen depends on the
    /// selected tab — the transition, its haptic, and its announcement
    /// must fire exactly once wherever the user is standing. The
    /// expanded workout's rest overlay owns expiry while it is
    /// presented (a skip-to-zero deliberately waits for confirmation).
    @discardableResult
    func endExpiredRestIfNeeded(now: Date = Date(), playsFeedback: Bool = true) -> Bool {
        guard pendingDiscardSession == nil,
              let session = activeSession,
              session.isResting,
              hasRestElapsed(session, now: now)
        else { return false }

        if playsFeedback {
            Haptics.swell()
            UIAccessibility.post(
                notification: .announcement,
                argument: "Rest complete. Ready for the next set."
            )
        }
        session.skipRest()
        return saveActiveSessionChanges(for: session.id)
    }

    /// A Live Activity Complete tap can arrive during a rest: the app was
    /// not running to end an elapsed rest, or the system showed the stale
    /// content slightly before the deadline. An elapsed rest ends through
    /// the expiry transition without its rest-over cue, since a completion
    /// follows at once. An early tap ends the rest as the overlay's skip
    /// does, because the tap explicitly asks for the next set.
    func endRestForExternalCompletion(now: Date = Date()) -> Bool {
        guard pendingDiscardSession == nil, let session = activeSession else { return false }
        guard session.isResting else { return true }
        if hasRestElapsed(session, now: now) {
            return endExpiredRestIfNeeded(now: now, playsFeedback: false)
        }
        session.skipRest()
        return saveActiveSessionChanges(for: session.id)
    }

    private func hasRestElapsed(_ session: WorkoutSession, now: Date) -> Bool {
        if let deadline = session.restEndsAt {
            return now >= deadline
        }
        guard let started = session.restStartedAt else { return false }
        return now.timeIntervalSince(started) >= session.restDuration
    }

    // MARK: - Restore / resume

    /// Restore the newest unarchived workout draft from disk. Called
    /// once AppRoot wires the model context. The sheet stays minimized
    /// on restore so a relaunch lands calmly on Today with the MiniBar
    /// ready to resume.
    func restoreActiveWorkoutIfNeeded() {
        guard activeSession == nil, let context = modelContext else { return }
        var descriptor = FetchDescriptor<WorkoutSession>(
            predicate: #Predicate { $0.completedAt == nil },
            sortBy: [SortDescriptor(\.startedAt, order: .reverse)]
        )
        descriptor.fetchLimit = 1
        do {
            guard let session = try context.fetch(descriptor).first else {
                // No saved session means any surviving ActivityKit state is stale.
                // This is harmless on ordinary no-session launches because `end`
                // sees no activities.
                AppDiagnostics.sessionTransition(kind: "restore", outcome: "none")
                SessionSideEffects.restore(nil, in: context)
                return
            }
            activeSession = session
            isWorkoutExpanded = false
            AppDiagnostics.sessionTransition(kind: "restore", outcome: "success")
            SessionSideEffects.restore(session, in: context)
        } catch {
            AppDiagnostics.sessionTransitionFailed(kind: "restore", error: error)
            SessionSideEffects.restore(nil, in: context)
        }
    }

    /// Resume a specific workout session by UUID, as handed to us by
    /// an NSUserActivity continue (Handoff banner, Siri Suggestion,
    /// or system restore). Fetches the session from SwiftData, sets
    /// it active, switches to Today, and expands the sheet. If the
    /// session is missing or already archived, this is a no-op.
    @discardableResult
    func continueWorkout(with id: UUID) -> Bool {
        guard pendingDiscardSession == nil, let context = modelContext else {
            return false
        }
        if let activeSession {
            guard activeSession.id == id else { return false }
            appState?.selectedTab = .today
            isWorkoutExpanded = true
            AppDiagnostics.sessionTransition(kind: "resume", outcome: "success")
            return true
        }
        var descriptor = FetchDescriptor<WorkoutSession>(
            predicate: #Predicate { $0.id == id && $0.completedAt == nil }
        )
        descriptor.fetchLimit = 1
        guard let session = try? context.fetch(descriptor).first else {
            return false
        }
        activeSession = session
        appState?.selectedTab = .today
        isWorkoutExpanded = true
        AppDiagnostics.sessionTransition(kind: "resume", outcome: "success")
        return true
    }

    // MARK: - Start

    /// Start a workout. Optionally provide a `template` session to
    /// repeat its structure (typically the most recent archived
    /// session). When `template` is nil the workout begins as a blank
    /// canvas.
    func startTodaysWorkout(basedOn template: WorkoutSession? = nil) {
        guard activeSession == nil else {
            isWorkoutExpanded = true
            return
        }
        let plan: [Exercise] = if let template, !template.orderedExercises.isEmpty {
            template.orderedExercises.map(Exercise.freshCopy(of:))
        } else {
            []
        }
        beginActiveWorkout(with: plan)
    }

    /// Start a fresh workout with the user's first catalog selection
    /// already attached. Today presents the exercise picker before
    /// calling this method, so the normal fresh-start path lands
    /// directly on a usable exercise card instead of an empty canvas.
    func startFreshWorkout(with item: ExerciseCatalogItem) {
        guard activeSession == nil else {
            isWorkoutExpanded = true
            return
        }
        let history = resolvedExerciseHistory()
        let summary = history?[item.historyKey]
        let firstExercise = Exercise.fresh(
            from: item,
            history: summary,
            sortOrder: 0
        )
        beginActiveWorkout(with: [firstExercise])
    }

    /// Start a workout from a saved template. Each TemplateExercise
    /// spawns a fresh Exercise with fixed or compatible remembered loads,
    /// preserving its target repetitions/duration (see
    /// `Exercise.fromTemplate(_:history:)`). The template's
    /// `lastUsedAt` is stamped so the Library list can highlight
    /// recent picks.
    func startWorkoutFromTemplate(_ template: WorkoutTemplate) {
        guard activeSession == nil else {
            isWorkoutExpanded = true
            return
        }
        let history = resolvedExerciseHistory()
        if let missing = template.orderedExercises.first(where: {
            $0.tracksResistance && $0.resolveLoad(history: history?[$0.historyKey]).weights == nil
        }) {
            lastSaveError = SaveErrorBox(
                TemplateStartingLoadRequired(exerciseName: missing.name),
                situation: .workoutStart,
                title: "Set starting load"
            )
            return
        }
        let plan = template.orderedExercises.map { templateExercise in
            Exercise.fromTemplate(
                templateExercise,
                history: history?[templateExercise.historyKey]
            )
        }
        beginActiveWorkout(with: plan) {
            template.lastUsedAt = Date()
        }
    }

    /// One O(1)-lookup index shared by every exercise factory in a
    /// startup operation. SessionAnalytics normally serves its
    /// background-built cache; before that is ready it performs one
    /// archive fetch rather than one fetch per exercise.
    private func resolvedExerciseHistory()
        -> [String: ExerciseHistorySummary]?
    {
        guard let context = modelContext else { return nil }
        return appState?.analytics.resolvedExerciseHistory(in: context)
    }

    /// The user's preferred default rest in seconds, read from
    /// UserDefaults at session creation time and baked into the new
    /// WorkoutSession.
    private var preferredRestDuration: TimeInterval {
        let seconds = UserDefaults.standard.object(forKey: SettingsKey.defaultRestSeconds) as? Int
            ?? SettingsDefaults.defaultRestSeconds
        return TimeInterval(seconds)
    }

    /// Insert and save a new draft workout before showing it. Without
    /// a model context (previews), falls back to an in-memory session.
    private func beginActiveWorkout(
        with plan: [Exercise],
        beforeSave: (() -> Void)? = nil
    ) {
        guard editingSession == nil else { return }
        guard let context = modelContext else {
            let session = WorkoutSession(
                exercises: plan,
                restDuration: preferredRestDuration
            )
            beforeSave?()
            activeSession = session
            isWorkoutExpanded = true
            return
        }

        var bodyweightDescriptor = FetchDescriptor<BodyWeightEntry>(
            predicate: #Predicate { $0.weight > 0 },
            sortBy: [SortDescriptor(\.date, order: .reverse)]
        )
        bodyweightDescriptor.fetchLimit = 1
        let bodyweight = (try? context.fetch(bodyweightDescriptor).first?.weight)
            ?? ExerciseLoad.unknownBodyweight
        let session = WorkoutSession(
            exercises: plan,
            restDuration: preferredRestDuration,
            bodyweightAtStart: bodyweight
        )

        context.insert(session)
        beforeSave?()
        do {
            try context.saveOrRollback()
            activeSession = session
            isWorkoutExpanded = true
            SessionSideEffects.handle(.started, session: session, in: context)
            AppDiagnostics.sessionTransition(kind: "start", outcome: "success")
        } catch {
            lastSaveError = SaveErrorBox(error, situation: .workoutStart)
            AppDiagnostics.sessionTransitionFailed(kind: "start", error: error)
        }
    }

    // MARK: - Minimize / expand

    func minimizeWorkout() {
        isWorkoutExpanded = false
        AppDiagnostics.sessionTransition(kind: "minimize", outcome: "success")
    }

    func expandWorkout() {
        guard activeSession != nil else { return }
        isWorkoutExpanded = true
        AppDiagnostics.sessionTransition(kind: "expand", outcome: "success")
    }

    /// Expand only if there's an active session. Used by the
    /// `resumeWorkout` incoming action.
    func expandIfActive() {
        if activeSession != nil {
            isWorkoutExpanded = true
        }
    }

    // MARK: - Discard / dismiss

    /// Begin throwing the active workout away. The sheet comes down
    /// first; `finalizePendingDiscard()` performs the SwiftData delete
    /// from the sheet's onDismiss callback so cascade deletion never
    /// mutates the hierarchy while it is still visible.
    func discardActiveWorkout() {
        guard let session = activeSession else { return }
        pendingDiscardSession = session
        isWorkoutExpanded = false
    }

    /// Complete a discard after the workout sheet is fully gone.
    /// Swipe-to-minimize also fires the sheet's onDismiss callback,
    /// but is a no-op because it never creates a pending discard.
    func finalizePendingDiscard() {
        guard let session = pendingDiscardSession else { return }
        if let context = modelContext {
            context.delete(session)
            do {
                try context.saveOrRollback()
                SessionSideEffects.handle(.discarded, session: session, in: context)
            } catch {
                pendingDiscardSession = nil
                lastSaveError = SaveErrorBox(error, situation: .workoutDiscard)
                AppDiagnostics.sessionTransitionFailed(kind: "discard", error: error)
                return
            }
        }
        pendingDiscardSession = nil
        activeSession = nil
        AppDiagnostics.sessionTransition(kind: "discard", outcome: "success")
    }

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

    /// Called when the user fully exits the workout — either via the
    /// close button (mid-workout) or the Done button (after the
    /// summary). Sessions with at least one logged set are archived
    /// to SwiftData; empty quits are discarded. On save failure the
    /// session is kept alive and `lastSaveError` is set so AppRoot
    /// can surface the standard alert.
    func dismissActiveWorkout() {
        guard let session = activeSession, session.totalSets > 0 else {
            if let session = activeSession, let context = modelContext {
                context.delete(session)
                do {
                    try context.saveOrRollback()
                    SessionSideEffects.handle(.discarded, session: session, in: context)
                } catch {
                    lastSaveError = SaveErrorBox(error, situation: .workoutDiscard)
                    AppDiagnostics.sessionTransitionFailed(kind: "discard", error: error)
                    return
                }
            }
            activeSession = nil
            isWorkoutExpanded = false
            AppDiagnostics.sessionTransition(kind: "discard", outcome: "success")
            return
        }

        let completedAtBeforeArchive = session.completedAt
        if completedAtBeforeArchive == nil {
            session.completedAt = Date()
        }
        session.normalizeUntrackedResistance()
        session.resetTransientState()

        guard let context = modelContext else {
            activeSession = nil
            isWorkoutExpanded = false
            return
        }
        do {
            try context.saveOrRollback()
            SessionSideEffects.handle(.archived, session: session, in: context)
            appState?.analytics.invalidate()
            activeSession = nil
            isWorkoutExpanded = false
            AppDiagnostics.sessionTransition(kind: "archive", outcome: "success")
        } catch {
            session.completedAt = completedAtBeforeArchive
            context.rollback()
            lastSaveError = SaveErrorBox(error, situation: .workoutFinish)
            AppDiagnostics.sessionTransitionFailed(kind: "archive", error: error)
        }
    }
}
