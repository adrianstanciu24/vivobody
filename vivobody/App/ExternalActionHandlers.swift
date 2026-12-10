//
//  ExternalActionHandlers.swift
//  vivobody
//
//  The shell's external entry points: URL scheme opens, Handoff continues,
//  and Spotlight taps become IncomingAction values for
//  WorkoutSessionController.handle(_:). Also advertises the running workout
//  as a Handoff activity so another device can continue it.
//

import CoreSpotlight
import Intents
import SwiftData
import SwiftUI

struct ExternalActionHandlers: ViewModifier {
    let workout: WorkoutSessionController
    @Environment(\.modelContext) private var modelContext

    func body(content: Content) -> some View {
        content
            .onOpenURL { url in
                if let action = IncomingActionParser.from(url: url) {
                    workout.handle(action)
                }
            }
            .userActivity(
                ContinueWorkoutActivity.activityType,
                isActive: workout.activeSession != nil
            ) { activity in
                guard let session = workout.activeSession else { return }
                advertise(session, in: activity)
            }
            .onContinueUserActivity(ContinueWorkoutActivity.activityType) { activity in
                handle(IncomingActionParser.fromContinueActivity(activity))
            }
            .onContinueUserActivity(CSSearchableItemActionType) { activity in
                handle(IncomingActionParser.fromSpotlightActivity(activity))
            }
    }

    /// A continue can arrive before the shell's first appear wires the
    /// controller's context.
    private func handle(_ action: IncomingAction?) {
        if workout.modelContext == nil {
            workout.modelContext = modelContext
        }
        if let action {
            workout.handle(action)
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
