//
//  SessionSideEffects.swift
//  vivobody
//
//  Single fan-out point for workout session lifecycle events.
//  Every restore / start / update / archive / discard / delete routes through here
//  so adding a future subscriber (watch sync, Analytics, etc.) is
//  one new line in one file, not a scattergun edit across AppState,
//  AppRoot, and every active-workout screen.
//

import SwiftData

/// The moments in a session's lifetime that trigger side effects.
enum SessionEvent {
    /// A new draft session was inserted and saved.
    case started
    /// A set was completed or rest state changed mid-workout.
    case updated
    /// The final value of a scrub interaction was persisted.
    /// Expensive external presentation updates coalesce independently.
    case scrubSettled
    /// The session was stamped `completedAt` and archived to history.
    case archived
    /// The session was thrown away without archiving.
    case discarded
    /// An archived session was deleted from History. The session is
    /// already deleted, so subscribers must not read it.
    case deleted
    /// An archived session finished editing in the workout screen.
    case edited
}

@MainActor
enum SessionSideEffects {
    /// Reconcile external active-workout presentation with the session that
    /// survived relaunch. A missing session also clears any stale ActivityKit
    /// state and publishes an empty active-workout widget snapshot.
    static func restore(
        _ session: WorkoutSession?,
        in context: ModelContext
    ) {
        if let session {
            WorkoutLiveActivityController.start(for: session)
        } else {
            WorkoutLiveActivityController.end(for: nil)
        }
        WidgetSnapshotWriter.writeActiveWorkout(in: context)
    }

    /// Publish the active workout to the widget, the Live Activity, and
    /// optionally the rest notification before returning. A background App
    /// Intent awaits this because iOS can suspend the process as soon as
    /// `perform()` returns, before coalesced or queued work runs.
    static func flushExternalPresentation(
        for session: WorkoutSession?,
        schedulingRestNotification: Bool,
        in context: ModelContext
    ) async {
        WidgetSnapshotWriter.writeActiveWorkoutNow(in: context)
        let notification = schedulingRestNotification
            ? RestNotificationController.scheduleIfResting(for: session)
            : nil
        await WorkoutLiveActivityController.flush()
        await notification?.value
    }

    /// The scene returned to the foreground, where the in-app rest timer
    /// covers the countdown, so a pending lock-screen chime is dropped.
    static func sceneDidBecomeActive() {
        RestNotificationController.cancelPending()
    }

    /// The scene left the foreground during a workout. A running rest
    /// schedules its chime because the in-app timer can no longer sound.
    static func sceneDidLeaveActive(during session: WorkoutSession) {
        RestNotificationController.scheduleIfResting(for: session)
    }

    static func clearAfterReset() {
        RestNotificationController.cancelPending()
        WorkoutLiveActivityController.end(for: nil)
        WidgetSnapshotWriter.clearAfterReset()
    }

    static func handle(
        _ event: SessionEvent,
        session: WorkoutSession,
        in context: ModelContext
    ) {
        switch event {
        case .started:
            WorkoutLiveActivityController.start(for: session)
            WidgetSnapshotWriter.writeAll(in: context)

        case .updated:
            WorkoutLiveActivityController.update(for: session)
            WidgetSnapshotWriter.writeActiveWorkout(in: context)

        case .scrubSettled:
            WorkoutLiveActivityController.scheduleSettledScrubUpdate(for: session)
            WidgetSnapshotWriter.writeActiveWorkout(in: context)

        case .archived:
            WorkoutLiveActivityController.end(for: session)
            WidgetSnapshotWriter.writeAll(in: context)
            ReviewRequestController.requestReviewIfEligible(afterArchiving: session, in: context)

        case .discarded:
            WorkoutLiveActivityController.end(for: session)
            WidgetSnapshotWriter.writeAll(in: context)

        case .deleted, .edited:
            WidgetSnapshotWriter.writeAll(in: context)
        }
    }
}
