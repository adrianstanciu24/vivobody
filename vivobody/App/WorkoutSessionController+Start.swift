//
//  WorkoutSessionController+Start.swift
//  vivobody
//
//  Starts a new workout draft (blank, from a first exercise, or from a
//  template), restores an unarchived draft at launch, and resumes a
//  specific draft from Handoff.
//

import Foundation
import SwiftData

extension WorkoutSessionController {
    // MARK: - Restore / resume

    /// Restore the newest unarchived workout draft from disk. Called
    /// once by `connect(to:)`. The sheet stays minimized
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
            template.orderedExercises.compactMap(Exercise.freshCopy(of:))
        } else {
            []
        }
        beginActiveWorkout(with: plan, routineName: template == nil ? "" : template?.routineName)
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
        beginActiveWorkout(with: plan, routineName: template.name) {
            template.lastUsedAt = Date()
        }
    }

    /// One O(1)-lookup index shared by every exercise factory in a
    /// startup operation. SessionAnalytics normally serves its
    /// background-built cache; before that is ready it performs one
    /// archive fetch rather than one fetch per exercise.
    func resolvedExerciseHistory()
        -> [String: ExerciseHistorySummary]?
    {
        guard let context = modelContext else { return nil }
        return appState?.analytics.resolvedExerciseHistory(in: context)
    }

    /// The user's preferred default rest in seconds, read from
    /// UserDefaults at session creation time and baked into the new
    /// WorkoutSession.
    private var preferredRestDuration: TimeInterval {
        TimeInterval(UserDefaults.standard.defaultRestSeconds)
    }

    /// Insert and save a new draft workout before showing it. Without
    /// a model context (previews), falls back to an in-memory session.
    private func beginActiveWorkout(
        with plan: [Exercise],
        routineName: String? = "",
        beforeSave: (() -> Void)? = nil
    ) {
        guard editingSession == nil else { return }
        guard let context = modelContext else {
            let session = WorkoutSession(
                exercises: plan,
                restDuration: preferredRestDuration
            )
            session.routineName = routineName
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

        session.routineName = routineName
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
}
