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
//  This file holds the session state, store wiring, scene-phase saves, and
//  the minimize, expand, discard, and archive transitions. Extensions cover the other jobs: +Start
//  (start, restore, resume), +DraftEditing (draft saves and edits), +Rest
//  (rest expiry), +ArchiveEditing (archived workouts), +SetCompletion, and
//  +IncomingActions.
//

import SwiftData
import SwiftUI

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
    private(set) var pendingDiscardSession: WorkoutSession?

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

    /// The SwiftData write context, wired once through `connect(to:)`.
    /// The shell's first appear or a background intent that arrives
    /// before any scene connects can run first; both pass the same main
    /// context. Nil in previews that don't supply a context.
    private(set) var modelContext: ModelContext?

    /// Weak back-reference to AppState for tab navigation and
    /// Spotlight presentation. Set by AppRoot after both objects
    /// are created.
    weak var appState: AppState?

    // MARK: - Store wiring

    /// Wire the shared main context and restore the unarchived draft. The
    /// first caller does both; later callers find the context already
    /// wired and change nothing.
    func connect(to context: ModelContext) {
        guard modelContext == nil else { return }
        modelContext = context
        restoreActiveWorkoutIfNeeded()
    }

    // MARK: - Scene phase

    /// Back in the foreground the in-app rest timer is the only voice.
    func sceneDidBecomeActive() {
        SessionSideEffects.sceneDidBecomeActive()
    }

    /// Persist in-memory scrub values and publish external presentation
    /// before the system can suspend the app.
    func sceneDidLeaveActive() {
        if let activeSession {
            saveActiveSessionChanges()
            SessionSideEffects.sceneDidLeaveActive(during: activeSession)
        } else if editingSession != nil {
            saveEditingSessionChanges()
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
