//
//  WidgetSnapshotBuilder.swift
//  vivobody
//
//  Turns SwiftData models and resolved analytics into the VivoKit snapshot
//  values the widgets read. Pure value building: no fetching, App Group
//  access, or WidgetKit reloads, which stay in WidgetSnapshotWriter.
//

import Foundation
import VivoKit

enum WidgetSnapshotBuilder {
    static func upNext(
        templates: [WorkoutTemplate],
        trainedToday: Bool,
        latestCompletedAt: Date?,
        unit: WeightUnit,
        bodyweight: Double?,
        load: TrainingLoadReport,
        now: Date
    ) -> UpNextSnapshot {
        let upNext = UpNext.compute(
            templates: templates,
            sessions: [],
            load: load,
            now: now,
            trainedToday: trainedToday
        )
        let readiness = ReadinessLine.readiness(
            lastCompletedAt: latestCompletedAt,
            load: load,
            now: now
        )?.phrase

        switch upNext.kind {
        case let .scheduled(template, _, easeOff):
            return UpNextSnapshot(
                kind: .scheduled,
                templateName: template.name,
                exerciseCount: template.orderedExercises.count,
                totalSets: template.totalPlannedSets,
                totalVolume: plannedVolume(template, bodyweight: bodyweight),
                easeOff: easeOff,
                restReason: nil,
                nextTemplateName: nil,
                daysUntil: 0,
                readinessPhrase: readiness,
                exercises: template.orderedExercises.map { exerciseSnapshot($0, unit: unit) }
            )

        case let .rest(reason, next, daysUntil, _):
            return UpNextSnapshot(
                kind: .rest,
                templateName: nil,
                exerciseCount: next?.orderedExercises.count ?? 0,
                totalSets: next?.totalPlannedSets ?? 0,
                totalVolume: next.map {
                    plannedVolume($0, bodyweight: bodyweight)
                } ?? 0,
                easeOff: false,
                restReason: reason == .offDay ? .offDay : .doneToday,
                nextTemplateName: next?.name,
                daysUntil: daysUntil,
                readinessPhrase: readiness,
                exercises: next?.orderedExercises.map { exerciseSnapshot($0, unit: unit) } ?? []
            )

        case .unscheduled:
            return UpNextSnapshot.empty
        }
    }

    static func activeWorkout(session: WorkoutSession?, unit: WeightUnit) -> ActiveWorkoutSnapshot {
        guard let session else { return .empty }
        let exercises = session.orderedExercises
        let safeIndex = min(max(session.activeExerciseIndex, 0), max(exercises.count - 1, 0))
        let exercise = exercises.indices.contains(safeIndex) ? exercises[safeIndex] : exercises.first
        let sets = exercise?.orderedSets ?? []
        let activeSetIndex = exercise.flatMap { session.activeSetIndex(for: $0) }
        // A fully logged exercise holds on its final set; falling back to
        // index 0 would fabricate a phantom "Set 1" on completed work.
        let activeSet = activeSetIndex.map { sets[$0] } ?? sets.last

        return ActiveWorkoutSnapshot(
            isActive: true,
            exerciseName: exercise?.name,
            exerciseIndex: safeIndex,
            totalExercises: exercises.count,
            setNumber: (activeSetIndex ?? max(sets.count - 1, 0)) + 1,
            plannedSets: sets.count,
            setSpec: activeSet.map { setSpec(for: $0, exercise: exercise, unit: unit) },
            isResting: session.isResting,
            restEndsAt: session.restEndsAt,
            restDuration: session.restDuration,
            totalVolume: session.totalVolume,
            totalSetsCompleted: session.totalSets
        )
    }

    // MARK: - Formatting

    private static func exerciseSnapshot(_ exercise: TemplateExercise, unit: WeightUnit) -> UpNextExerciseSnapshot {
        UpNextExerciseSnapshot(name: exercise.name, setSpec: templateSpec(exercise, unit: unit))
    }

    private static func templateSpec(_ exercise: TemplateExercise, unit: WeightUnit) -> String {
        if let first = exercise.orderedSets.first {
            let count = exercise.orderedSets.count
            switch exercise.trackingMode {
            case .reps:
                let base = "\(count) × \(first.reps)"
                guard let load = exercise.loadMode.summaryLoadLabel(
                    exercise.trackedWeight(first.weight),
                    unit: unit
                ) else {
                    return base
                }
                return "\(base) @ \(load)"
            case .duration:
                let duration = DurationFormatter.compact(first.duration)
                let base = "\(count) × \(duration) \(exercise.modality.durationLabelLowercased)"
                guard let load = exercise.loadMode.summaryLoadLabel(
                    exercise.trackedWeight(first.weight),
                    unit: unit
                ) else {
                    return base
                }
                return "\(base) @ \(load)"
            }
        }

        switch exercise.trackingMode {
        case .reps:
            let base = "\(exercise.plannedSets) × \(exercise.plannedReps)"
            guard let load = exercise.loadMode.summaryLoadLabel(
                exercise.trackedWeight(exercise.plannedWeight),
                unit: unit
            ) else { return base }
            return "\(base) @ \(load)"
        case .duration:
            let duration = DurationFormatter.compact(exercise.plannedDuration)
            let base = "\(exercise.plannedSets) × \(duration) \(exercise.modality.durationLabelLowercased)"
            guard let load = exercise.loadMode.summaryLoadLabel(
                exercise.trackedWeight(exercise.plannedWeight),
                unit: unit
            ) else { return base }
            return "\(base) @ \(load)"
        }
    }

    private static func plannedVolume(
        _ template: WorkoutTemplate,
        bodyweight: Double?
    ) -> Double {
        template.exercises.reduce(0) { total, exercise in
            guard exercise.modality.supportsComparableTonnage(
                for: exercise.trackingMode,
                loadMode: exercise.loadMode
            ) else { return total }
            if !exercise.orderedSets.isEmpty {
                return total + exercise.orderedSets.reduce(0) { subtotal, set in
                    guard let load = plannedLoad(
                        for: exercise,
                        loggedWeight: set.weight,
                        bodyweight: bodyweight
                    ) else {
                        return subtotal
                    }
                    return subtotal + load * Double(set.reps)
                }
            }
            guard let load = plannedLoad(
                for: exercise,
                loggedWeight: exercise.plannedWeight,
                bodyweight: bodyweight
            ) else { return total }
            return total + Double(exercise.plannedSets * exercise.plannedReps) * load
        }
    }

    /// Bodyweight-derived tonnage is unavailable until the user has
    /// supplied body weight. External load remains independently known.
    private static func plannedLoad(
        for exercise: TemplateExercise,
        loggedWeight: Double,
        bodyweight: Double?
    ) -> Double? {
        switch exercise.loadMode {
        case .external:
            return exercise.loadProfile.effectiveLoad(
                loggedWeight: loggedWeight,
                bodyweight: 0
            )
        case .bodyweightAdded, .assistanceSubtracted:
            guard let bodyweight else { return nil }
            return exercise.loadProfile.effectiveLoad(
                loggedWeight: loggedWeight,
                bodyweight: bodyweight
            )
        case .nonComparable:
            return nil
        }
    }

    private static func setSpec(for set: WorkoutSet, exercise: Exercise?, unit: WeightUnit) -> String {
        guard let exercise else { return "" }
        return SetSpecFormatter.format(
            weight: exercise.trackedWeight(set.weight),
            reps: set.reps,
            duration: set.duration,
            trackingMode: exercise.trackingMode,
            loadMode: exercise.loadMode,
            unit: unit
        )
    }
}
