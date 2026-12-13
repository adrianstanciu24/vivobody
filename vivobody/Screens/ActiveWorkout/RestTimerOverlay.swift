//
//  RestTimerOverlay.swift
//  vivobody
//
//  Full-screen overlay that hosts the BreathingTimer between sets. On a
//  wide window the timer and its scrim cover only the set's lane, clear of
//  the fold, and the identity and setup lane stays usable.
//  Identity-rotates on each rest so a fresh timer is constructed every
//  time (the BreathingTimer reads its duration at init and would
//  otherwise stick to a stale end time).
//

import SwiftData
import SwiftUI
import UIKit
import VivoKit

struct RestTimerOverlay: View {
    @Bindable var session: WorkoutSession
    var onMinimize: (() -> Void)? = nil
    var onSessionUpdate: (() -> Void)? = nil
    /// The horizontal extent the timer sits in on a wide window, clear of
    /// the fold. The scrim still covers the whole window.
    var contentExtent: ClosedRange<CGFloat>? = nil
    /// Where the scrim starts on a wide window. The scrim covers only the
    /// timer's side, so the leading lane stays usable during rest. Nil
    /// covers the whole window.
    var scrimLeadingEdge: CGFloat? = nil

    @State private var notificationAuthorization: RestNotificationAuthorization?

    @AppStorage(SettingsKey.restNotificationsEnabled)
    private var restNotificationsEnabled: Bool = SettingsDefaults.restNotificationsEnabled

    @AppStorage(SettingsKey.hasSeenRestNotificationPrimer)
    private var hasSeenNotificationPrimer: Bool = SettingsDefaults.hasSeenRestNotificationPrimer

    /// Bumped each time a rest begins so the BreathingTimer inside is
    /// reconstructed with a fresh `duration` rather than reusing its
    /// stored `@State` from a previous rest.
    @State private var instanceID: Int = 0

    var body: some View {
        let next = upcoming
        ZStack {
            // A lane is measured inside the horizontal safe area, so a
            // partial scrim keeps the leading inset.
            Surface.background.opacity(0.92)
                .padding(.leading, scrimLeadingEdge ?? 0)
                .ignoresSafeArea(edges: scrimLeadingEdge == nil ? .all : [.vertical, .trailing])

            BreathingTimer(
                duration: max(1, session.restRemaining),
                totalDuration: session.restDuration,
                nextSetLabel: next?.name,
                nextPosition: next?.position,
                prescription: next?.prescription,
                onMinimize: onMinimize,
                onComplete: {
                    session.skipRest()
                    saveRestState()
                },
                onSkip: {
                    session.skipRest()
                    saveRestState()
                },
                onExtend: { seconds in
                    session.didExtendRest(by: seconds)
                    saveRestState()
                }
            )
            .id(instanceID)
            .safeAreaInset(edge: .bottom, spacing: Space.sm) {
                if shouldShowNotificationPrimer {
                    RestNotificationPrimerCard(
                        onNotNow: dismissNotificationPrimer,
                        onTurnOn: enableRestNotifications
                    )
                    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                    .padding(.horizontal, Space.gutter)
                }
            }
            .horizontallyPlaced(in: contentExtent)
        }
        // Bump the instance whenever a brand new rest BEGINS
        // (restStartedAt becomes a non-nil value), so the
        // BreathingTimer is rebuilt with the fresh remaining time.
        // We deliberately ignore transitions to nil — those happen
        // when rest is ending, and rebuilding the timer mid-dismiss
        // produces a 1-second flicker that masks the dismissal.
        .onChange(of: session.restStartedAt, initial: true) { _, new in
            if new != nil {
                instanceID += 1
            }
        }
        .task(id: instanceID) {
            await refreshNotificationAuthorization()
        }
    }

    private var shouldShowNotificationPrimer: Bool {
        !hasSeenNotificationPrimer &&
            !restNotificationsEnabled &&
            notificationAuthorization == .notDetermined
    }

    private func dismissNotificationPrimer() {
        hasSeenNotificationPrimer = true
        Haptics.soft(playsSound: false)
    }

    private func enableRestNotifications() {
        hasSeenNotificationPrimer = true
        Task { @MainActor in
            restNotificationsEnabled = await RestNotificationController.requestAuthorization()
            notificationAuthorization = await RestNotificationController.authorizationStatus()
            if restNotificationsEnabled {
                Haptics.soft(playsSound: false)
            }
        }
    }

    private func refreshNotificationAuthorization() async {
        let status = await RestNotificationController.authorizationStatus()
        notificationAuthorization = status
        if status == .authorized, UserDefaults.standard.restNotificationsPreference == nil {
            // Migrate users who accepted the former automatic request.
            restNotificationsEnabled = true
        } else if status != .authorized {
            restNotificationsEnabled = false
        }
    }

    @AppStorage(SettingsKey.weightUnit) private var unitRaw = SettingsDefaults.weightUnit

    private struct Next {
        let name: String
        var position: String?
        var prescription: String?
    }

    private var upcoming: Next? {
        let exercises = session.orderedExercises
        guard exercises.indices.contains(session.activeExerciseIndex) else { return nil }
        let exercise = exercises[session.activeExerciseIndex]
        let members = session.supersetMembers(of: exercise)
        guard let index = session.activeSetIndex(for: exercise) else {
            return Next(name: members.count >= 2 ? "Superset complete" : "Exercise complete")
        }
        if members.count >= 2 {
            return Next(name: members.map(\.name).joined(separator: " + "),
                        position: "Round \(index + 1) of \(session.supersetRoundCount(of: exercise))")
        }
        let sets = exercise.orderedSets
        let set = sets[index]
        let weight = exercise.trackedWeight(set.weight)
        let unit = WeightUnit(rawValue: unitRaw) ?? .lb
        let load = exercise.loadMode.loggedLoadLabel(weight, unit: unit, includeUnit: true)
        let prescription: String
        switch exercise.trackingMode {
        case .reps:
            let reps = CountLabel.string(set.reps, "rep")
            prescription = load.map { "\($0) × \(reps)" } ?? reps
        case .duration:
            let time = DurationFormatter.compact(set.duration)
            prescription = weight > 0 ? load.map { "\($0) × \(time)" } ?? time : time
        }
        return Next(name: exercise.name, position: "Set \(index + 1) of \(sets.count)", prescription: prescription)
    }

    private func saveRestState() {
        onSessionUpdate?()
    }
}
