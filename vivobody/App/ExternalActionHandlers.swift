//
//  ExternalActionHandlers.swift
//  vivobody
//
//  The shell's external entry points: URL scheme opens, Handoff continues,
//  and Spotlight taps become IncomingAction values routed through
//  AppIntentRouter, which holds them until the active workout is restored.
//  Also advertises the running workout as a Handoff activity so another
//  device can continue it.
//

import CoreSpotlight
import Intents
import SwiftUI

struct ExternalActionHandlers: ViewModifier {
    let workout: WorkoutSessionController
    let router: AppIntentRouter

    func body(content: Content) -> some View {
        content
            .onOpenURL { url in
                perform(IncomingActionParser.from(url: url))
            }
            .userActivity(
                ContinueWorkoutActivity.activityType,
                isActive: workout.activeSession != nil
            ) { activity in
                guard let session = workout.activeSession else { return }
                advertise(session, in: activity)
            }
            .onContinueUserActivity(ContinueWorkoutActivity.activityType) { activity in
                perform(IncomingActionParser.fromContinueActivity(activity))
            }
            .onContinueUserActivity(CSSearchableItemActionType) { activity in
                perform(IncomingActionParser.fromSpotlightActivity(activity))
            }
    }

    /// A cold launch can deliver an action before the shell's first appear
    /// wires the store and restores the draft, or while onboarding or
    /// catalog preparation still covers the tabs.
    private func perform(_ action: IncomingAction?) {
        if let action {
            router.perform(action)
        }
    }

    private func advertise(_ session: WorkoutSession, in activity: NSUserActivity) {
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
}
