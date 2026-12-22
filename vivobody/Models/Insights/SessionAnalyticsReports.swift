//
//  SessionAnalyticsReports.swift
//  vivobody
//
//  Immutable core and Insights-tier report payloads derived from one
//  analytics accumulator and safe to cross the worker boundary.
//

import Foundation
import VivoKit

extension SessionAnalytics {
    /// Reports shared by Today, Me, Insights, and exercise-library
    /// surfaces. Every stored value is safe to cross back from the
    /// background worker.
    nonisolated struct CoreReports {
        let volume: [MuscleVolumeStat]
        let groupVolume: [MuscleGroup: Double]
        let development: MuscleDevelopment.State
        let muscleMap: MuscleMapReport
        let strength: StrengthOutlookBoard
        let progress: [ExerciseProgress]
        let standingRecords: [StandingRecord]
        let load: TrainingLoadReport
        let workoutLoadBaseline: WorkoutLoadBaseline
        let consistency: ConsistencyReport
        let exerciseHistory: [String: ExerciseHistorySummary]
        let lastInstances: [String: LastExerciseInstance]
        let exerciseDetail: ExerciseDetailReports
        let overview: ArchiveOverview
        let trainingDays: [TrainingBoard.Day]

        nonisolated static func make(
            from common: AnalyticsAccumulator,
            now: Date,
            isCancelled: @Sendable () -> Bool = { false }
        ) -> CoreReports {
            make(
                from: common,
                now: now,
                isCancelled: isCancelled,
                checkpoint: {}
            )
        }

        nonisolated static func make(
            from common: AnalyticsAccumulator,
            now: Date,
            isCancelled: @Sendable () -> Bool,
            checkpoint: @Sendable () throws -> Void
        ) rethrows -> CoreReports {
            let progress = common.progressByExercise(
                isCancelled: isCancelled
            )
            let standingRecords = progress.standingRecords
            try checkpoint()
            let muscle = try muscleReports(
                from: common,
                now: now,
                isCancelled: isCancelled,
                checkpoint: checkpoint
            )
            let strength = StrengthOutlookBoard.compute(
                progress: progress,
                now: now,
                isCancelled: isCancelled
            )
            try checkpoint()
            let training = try trainingReports(
                from: common,
                now: now,
                isCancelled: isCancelled,
                checkpoint: checkpoint
            )
            let exercise = try exerciseReports(
                from: common,
                progress: progress,
                strength: strength,
                weeklyVolume: muscle.volume,
                now: now,
                isCancelled: isCancelled,
                checkpoint: checkpoint
            )
            let overview = common.archiveOverview(
                progress: progress,
                now: now,
                isCancelled: isCancelled
            )
            try checkpoint()
            let groupVolume = common.allTimeMuscleGroupVolume(
                now: now,
                isCancelled: isCancelled
            )
            try checkpoint()
            return CoreReports(
                volume: muscle.volume,
                groupVolume: groupVolume,
                development: muscle.development,
                muscleMap: muscle.muscleMap,
                strength: strength,
                progress: progress,
                standingRecords: standingRecords,
                load: training.load,
                workoutLoadBaseline: training.workoutLoadBaseline,
                consistency: training.consistency,
                exerciseHistory: exercise.history,
                lastInstances: exercise.lastInstances,
                exerciseDetail: exercise.detail,
                overview: overview,
                trainingDays: common.trainingDays(now: now)
            )
        }

        private nonisolated static func muscleReports(
            from common: AnalyticsAccumulator,
            now: Date,
            isCancelled: @Sendable () -> Bool,
            checkpoint: @Sendable () throws -> Void
        ) rethrows -> (
            volume: [MuscleVolumeStat],
            development: MuscleDevelopment.State,
            muscleMap: MuscleMapReport
        ) {
            let volume = common.muscleVolume(
                now: now,
                isCancelled: isCancelled
            )
            try checkpoint()
            let development = MuscleDevelopment.simulate(
                from: common,
                now: now,
                isCancelled: isCancelled
            )
            try checkpoint()
            // The map details sheet shows a two-week work rate: the
            // seven-day count swings wildly for muscles trained once a
            // week, which is most of them. Weekly `volume` stays 7-day
            // for the hypertrophy-landmark surfaces.
            let mapVolume = common.muscleVolume(
                window: 14 * 86400,
                now: now,
                isCancelled: isCancelled
            )
            let muscleMap = MuscleMapReport.compute(
                accumulator: common,
                development: development,
                volume: mapVolume,
                now: now,
                isCancelled: isCancelled
            )
            try checkpoint()
            return (volume, development, muscleMap)
        }

        private nonisolated static func trainingReports(
            from common: AnalyticsAccumulator,
            now: Date,
            isCancelled: @Sendable () -> Bool,
            checkpoint: @Sendable () throws -> Void
        ) rethrows -> (
            load: TrainingLoadReport,
            workoutLoadBaseline: WorkoutLoadBaseline,
            consistency: ConsistencyReport
        ) {
            let load = common.trainingLoad(
                now: now,
                isCancelled: isCancelled
            )
            try checkpoint()
            let workoutLoadBaseline = WorkoutLoadBaseline.make(
                from: common.sessions
            )
            try checkpoint()
            let consistency = common.consistency(
                now: now,
                isCancelled: isCancelled
            )
            try checkpoint()
            return (load, workoutLoadBaseline, consistency)
        }

        private nonisolated static func exerciseReports(
            from common: AnalyticsAccumulator,
            progress: [ExerciseProgress],
            strength: StrengthOutlookBoard,
            weeklyVolume: [MuscleVolumeStat],
            now: Date,
            isCancelled: @Sendable () -> Bool,
            checkpoint: @Sendable () throws -> Void
        ) rethrows -> (
            history: [String: ExerciseHistorySummary],
            lastInstances: [String: LastExerciseInstance],
            detail: ExerciseDetailReports
        ) {
            let history = common.exerciseHistoryByExercise(
                isCancelled: isCancelled
            )
            let lastInstances = history.compactMapValues {
                $0.lastExerciseInstance
            }
            try checkpoint()
            let series = common.staminaSeries(now: now, isCancelled: isCancelled)
            try checkpoint()
            let detail = ExerciseDetailReports.make(
                from: common,
                history: history,
                progress: progress,
                strength: strength,
                weeklyVolume: weeklyVolume,
                stamina: Dictionary(grouping: series, by: \.historyKey).mapValues(ExerciseStamina.init(series:)),
                now: now,
                isCancelled: isCancelled
            )
            try checkpoint()
            return (history, lastInstances, detail)
        }
    }

    /// Reports whose only app consumer is Insights.
    nonisolated struct DeepReports {
        let anatomy: AnatomyHeatmap
        let dominance: ExerciseDominanceBoard
        let intensity: IntensityMix
        let intensityWeeks: [IntensityWeek]
        let migration: RepRangeMigrationReport
        let composition: CompositionSplit
        let movementCoverage: MovementCoverage
        let muscleDirectness: MuscleDirectness
        let symmetry: AntagonistBoard
        let consistency: ConsistencyReport

        nonisolated static func make(
            from common: AnalyticsAccumulator,
            now: Date,
            consistency: ConsistencyReport? = nil
        ) -> DeepReports {
            make(
                from: common,
                now: now,
                consistency: consistency,
                isCancelled: { false },
                checkpoint: {}
            )
        }

        nonisolated static func make(
            from common: AnalyticsAccumulator,
            now: Date,
            consistency: ConsistencyReport?,
            isCancelled: @Sendable () -> Bool,
            checkpoint: @Sendable () throws -> Void
        ) rethrows -> DeepReports {
            let anatomy = AnatomyHeatmap(from: common, now: now, isCancelled: isCancelled)
            try checkpoint()
            let dominance = common.exerciseDominance(
                now: now,
                isCancelled: isCancelled
            )
            try checkpoint()
            let intensity = common.intensityMix(
                now: now,
                isCancelled: isCancelled
            )
            try checkpoint()
            let intensityWeeks = common.weeklyIntensity(
                now: now,
                isCancelled: isCancelled
            )
            try checkpoint()
            let migration = common.repRangeMigration(
                now: now,
                isCancelled: isCancelled
            )
            try checkpoint()
            let composition = common.compoundIsolationSplit(
                now: now,
                isCancelled: isCancelled
            )
            try checkpoint()
            let symmetry = common.antagonistBalance(
                now: now,
                isCancelled: isCancelled
            )
            try checkpoint()
            let movementCoverage = common.movementCoverage(now: now, isCancelled: isCancelled)
            try checkpoint()
            let muscleDirectness = common.muscleDirectness(now: now, isCancelled: isCancelled)
            try checkpoint()
            let resolvedConsistency: ConsistencyReport
            if let consistency {
                resolvedConsistency = consistency
            } else {
                resolvedConsistency = common.consistency(
                    now: now,
                    isCancelled: isCancelled
                )
                try checkpoint()
            }
            return DeepReports(
                anatomy: anatomy,
                dominance: dominance,
                intensity: intensity,
                intensityWeeks: intensityWeeks,
                migration: migration,
                composition: composition,
                movementCoverage: movementCoverage,
                muscleDirectness: muscleDirectness,
                symmetry: symmetry,
                consistency: resolvedConsistency
            )
        }
    }

    /// One coherent Insights payload. Core and deep reports are
    /// published together only after both were built from the same
    /// fingerprint and accumulator.
    nonisolated struct InsightsReports {
        let core: CoreReports
        let deep: DeepReports
    }

    /// Widget-only analytics derived beside the core tier from the
    /// same accumulator.
    nonisolated struct WidgetReports {
        let consistency: ConsistencySnapshot
        let board: TrainingBoard
        let history: [String: ExerciseHistorySummary]
        let load: TrainingLoadReport
        let record: RecordStep?
        let overview: ArchiveOverview
    }
}
