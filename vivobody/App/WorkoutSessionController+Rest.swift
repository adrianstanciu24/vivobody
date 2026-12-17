//
//  WorkoutSessionController+Rest.swift
//  vivobody
//
//  Ends rest intervals whose deadline has passed, from the shell clock or
//  from an external set completion.
//

import Foundation
import UIKit

extension WorkoutSessionController {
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
            Haptics.restComplete()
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
}
