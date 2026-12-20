//
//  TodayStartControls.swift
//  vivobody
//
//  Today’s persistent workout controls. One prominent action reflects the
//  current state: resume an active session, start the sole fresh path, or open
//  the workout chooser for scheduled, repeat, and saved-template decisions.
//

import SwiftUI
import VivoKit

extension TodayScreen {
    /// The stable start position adapts only when Fresh is the sole path.
    /// Once history or a saved template provides a real choice, the chooser
    /// owns scheduled, Repeat, Fresh, and saved-template decisions.
    var startCTA: some View {
        PrimaryActionButton(
            instrument: true,
            title: startsFreshDirectly ? "Start fresh workout" : "Start workout",
            icon: "arrow.right",
            accent: Ink.studio,
            inputLabels: startsFreshDirectly
                ? ["Start fresh workout", "Start fresh", "New workout"]
                : ["Start workout", "Start", "Begin"]
        ) {
            isStartRequested = true
        }
        .accessibilityIdentifier("todayStartWorkoutButton")
        .accessibilityHint(
            startsFreshDirectly
                ? "Opens the exercise picker for a fresh workout"
                : "Opens workout options"
        )
        .accessibilitySortPriority(100)
    }

    var startsFreshDirectly: Bool {
        WorkoutStartFlow.startsFreshDirectly(lastSession: latestSession, templates: templates)
    }

    /// A running workout replaces every start path. Its clocks are system
    /// timer text, so they tick without re-rendering the Today screen.
    func activeWorkoutCTA(_ session: WorkoutSession) -> some View {
        PrimaryActionButton(
            instrument: true,
            title: session.isAllComplete ? "Finish workout" : "Resume workout",
            subtitle: activeWorkoutStatus(session),
            icon: "arrow.right",
            accent: Ink.studio,
            inputLabels: session.isAllComplete
                ? ["Finish workout", "Finish", "Workout"]
                : ["Resume workout", "Resume", "Workout"]
        ) {
            appState.workout.expandWorkout()
        }
        .activeWorkoutTransitionSource(.resumeBar)
        .accessibilityIdentifier("activeWorkoutResumeBar")
        .accessibilityHint(
            session.isAllComplete
                ? "Opens the workout to finish and save it"
                : "Opens the workout you have in progress"
        )
        .accessibilitySortPriority(100)
    }

    /// Elapsed time plus the one thing the workout is waiting on.
    func activeWorkoutStatus(_ session: WorkoutSession) -> Text {
        let elapsed = Text(
            timerInterval: min(session.startedAt, .now) ... Date.distantFuture,
            countsDown: false
        )
        if session.isAllComplete {
            return Text("\(elapsed)  ·  All sets logged")
        }
        if let deadline = session.restDeadline {
            let rest = Text(timerInterval: min(.now, deadline) ... deadline, countsDown: true)
            return Text("\(elapsed)  ·  Rest \(rest)")
        }
        let exercises = session.orderedExercises
        if exercises.indices.contains(session.activeExerciseIndex) {
            let exercise = exercises[session.activeExerciseIndex]
            if let next = session.activeSetIndex(for: exercise) {
                return Text("\(elapsed)  ·  Set \(next + 1) of \(exercise.orderedSets.count)")
            }
        }
        return elapsed
    }

    /// A draft waiting for the workout sheet to dismiss is already gone as
    /// far as the persistent bar is concerned.
    var barSession: WorkoutSession? {
        appState.workout.isDiscardPending ? nil : appState.workout.activeSession
    }

    /// An active workout always wins; otherwise one stable action either opens
    /// the sole fresh path or the chooser, where multiple paths get hierarchy.
    var pinnedStartBar: some View {
        let restore = appState.cloudSync.restore
        return VStack(spacing: Space.md) {
            if let session = barSession {
                activeWorkoutCTA(session)
            } else {
                // History arriving from iCloud sits beside the start action,
                // so an empty Today reads as filling rather than new.
                if restore.isVisible {
                    CloudRestoreStatus(phase: restore)
                        .transition(.opacity.combined(with: .scale(scale: 0.94, anchor: .bottom)))
                }
                if catalogReady {
                    startCTA
                } else {
                    InstrumentLoading(label: "Preparing exercises")
                        .frame(minHeight: Space.actionMin)
                }
            }
        }
        .animation(.spring(response: 0.45, dampingFraction: 0.88), value: restore.isVisible)
        // Persistent navigation stays compact; accessibility labels remain full.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .padding(.horizontal, Space.gutter)
        .padding(.top, Space.lg)
        .padding(.bottom, Space.sm)
        // The soft scroll edge alone let content smear visibly beneath the
        // button and beside the collapsed tab pill. The bar fades in over
        // its top padding, then stays opaque down to the screen edge.
        .background {
            VStack(spacing: 0) {
                LinearGradient(
                    colors: [Surface.instrument.opacity(0), Surface.instrument],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: Space.lg)
                Surface.instrument
            }
            .ignoresSafeArea(edges: .bottom)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    /// The template due today, if Up Next resolved one. Keeping this adapter
    /// beside the start controls avoids leaking presentation into UpNext.
    func scheduledTemplate(in upNext: UpNext) -> WorkoutTemplate? {
        guard case let .scheduled(template, _, _) = upNext.kind else { return nil }
        return template
    }
}
