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
    static func trainingBoard(templates: [WorkoutTemplate], reports: SessionAnalytics.WidgetReports, unit: WeightUnit) -> TrainingBoard {
        var board = reports.board
        let lifts = Dictionary(board.lifts.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        board.routines = templates.sorted(by: UpNext.rotationOrder).map { template in
            let exercises = template.orderedExercises.map { exercise in
                let previous = lifts[exercise.historyKey].flatMap { lift in
                    lift.values.last.map { lift.label($0, unit: unit) }
                }
                let resolved = exercise.resolveLoad(history: reports.history[exercise.historyKey])
                return UpNextExerciseSnapshot(name: exercise.name, setSpec: templateSpec(exercise, unit: unit, weight: resolved.weights?.first), previous: previous)
            }
            return TrainingBoard.Routine(id: template.id, name: template.name, weekdays: template.scheduledWeekdays, groups: groups(template), minutes: TodayUpNextPresentation.estimatedMinutes(sets: template.totalPlannedSets, defaultRestSeconds: UserDefaults.standard.defaultRestSeconds), exercises: exercises)
        }
        board.record = reports.record.map { record($0, unit: unit) }
        if let since = reports.overview.trainingSince, reports.overview.totalWorkouts > 0 {
            board.lifetime = .init(workouts: reports.overview.totalWorkouts, since: since, angle: reports.overview.trainingPrint.angle)
        }
        return board
    }

    /// Most planned sets first, so the first group names the workout.
    private static func groups(_ template: WorkoutTemplate) -> [String] {
        var sets: [MuscleGroup: Int] = [:]
        for exercise in template.orderedExercises {
            sets[exercise.group, default: 0] += exercise.effectiveSetCount
        }
        let order = template.muscleGroups
        return order.indices.sorted {
            let a = sets[order[$0], default: 0], b = sets[order[$1], default: 0]
            return a == b ? $0 < $1 : a > b
        }.map { order[$0].displayName }
    }

    /// The part that names the record goes in `value`, drawn large. Everything
    /// that qualifies it goes in `detail`.
    private static func record(_ step: RecordStep, unit: WeightUnit) -> TrainingBoard.Record {
        let point = step.record.point
        let weighted = point.topWeight > 0 && (point.trackingMode == .reps || point.performanceSemanticKind.comparesLoad)
        let value: String
        let detail: String
        if weighted {
            let amount = point.trackingMode == .reps ? "\(point.topReps)" : DurationFormatter.string(point.topDuration)
            let load = WeightFormatter.string(point.topWeight, unit: unit, includeUnit: false)
            value = point.loadMode == .bodyweightAdded ? "+\(load)" : load
            detail = "\(unit.symbol)\(point.loadMode == .assistanceSubtracted ? " assist" : "") × \(amount)"
        } else if point.trackingMode == .duration {
            value = DurationFormatter.string(point.topDuration)
            detail = "min"
        } else {
            value = "\(point.topReps)"
            detail = point.topReps == 1 ? "rep" : "reps"
        }
        return .init(name: step.record.name, value: value, detail: detail, gain: gain(step, unit: unit), date: step.record.date)
    }

    private static func gain(_ step: RecordStep, unit: WeightUnit) -> String? {
        guard let previous = step.previous else { return nil }
        let point = step.record.point
        let load = point.topWeight - previous.topWeight
        if point.performanceSemanticKind.comparesLoad || point.trackingMode == .reps, abs(load) >= 0.05 {
            // Less help is the improvement on an assisted lift.
            let improved = point.loadMode == .assistanceSubtracted ? load < 0 : load > 0
            return improved ? "\(load > 0 ? "+" : "−")\(WeightFormatter.string(abs(load), unit: unit))" : nil
        }
        if point.trackingMode == .duration {
            let seconds = Int((point.topDuration - previous.topDuration).rounded())
            return seconds > 0 ? "+\(seconds)s" : nil
        }
        let reps = point.topReps - previous.topReps
        return reps > 0 ? "+\(reps) \(reps == 1 ? "rep" : "reps")" : nil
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

    private static func templateSpec(_ exercise: TemplateExercise, unit: WeightUnit, weight: Double?) -> String {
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
                exercise.trackedWeight(weight ?? 0),
                unit: unit
            ) else { return base }
            return "\(base) @ \(load)"
        case .duration:
            let duration = DurationFormatter.compact(exercise.plannedDuration)
            let base = "\(exercise.plannedSets) × \(duration) \(exercise.modality.durationLabelLowercased)"
            guard let load = exercise.loadMode.summaryLoadLabel(
                exercise.trackedWeight(weight ?? 0),
                unit: unit
            ) else { return base }
            return "\(base) @ \(load)"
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
