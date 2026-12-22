//
//  SessionAnalyticsWidgetProjection.swift
//  vivobody
//
//  Pure projection from core session analytics into versioned widget
//  snapshots, without traversing SwiftData or replaying the archive.
//

import Foundation
import VivoKit

extension SessionAnalytics {
    nonisolated static func makeWidgetReports(
        core: CoreReports
    ) -> WidgetReports {
        let consistency = core.consistency
        let consistencySnapshot = ConsistencySnapshot(
            weeks: consistency.weeks.map { column in
                column.map {
                    ConsistencyDaySnapshot(
                        date: $0.date,
                        level: $0.level,
                        isInRange: $0.isInRange,
                        isToday: $0.isToday
                    )
                }
            },
            sessionsPerWeek: consistency.sessionsPerWeek,
            weekStreak: consistency.weekStreak,
            averageRIR: consistency.averageRIR,
            daysTrained: consistency.daysTrainedInWindow,
            weeklyVolume: consistency.weeks.map { column in
                column.filter(\.isInRange).reduce(0) { $0 + $1.sets }
            }
        )

        var board = TrainingBoard()
        let today = consistency.weeks.joined().first(where: \.isToday)?.date ?? Date()
        for entry in core.muscleMap.entries {
            guard let days = entry.daysSinceLastTrained,
                  let date = Calendar.current.date(byAdding: .day, value: -days, to: today) else { continue }
            let group = entry.muscle.group.displayName
            board.lastTrained[group] = max(board.lastTrained[group] ?? .distantPast, date)
        }
        board.lifts = core.progress.compactMap(lift).sorted { $0.date > $1.date }
        board.easeOff = core.load.verdict == .high
        board.days = core.trainingDays
        return WidgetReports(consistency: consistencySnapshot, board: board, history: core.exerciseHistory, load: core.load,
                             record: core.progress.compactMap(RecordStep.init).max { $0.recency < $1.recency }, overview: core.overview)
    }

    private nonisolated static func lift(_ progress: ExerciseProgress) -> TrainingBoard.Lift? {
        guard let last = progress.points.last else { return nil }
        let metric: TrainingBoard.Lift.Metric = if last.trackingMode == .duration {
            .seconds
        } else if let load = last.historyTopLoad, load > 0, last.loadMode != .nonComparable {
            .load
        } else {
            .reps
        }
        let values = progress.points.compactMap { point -> Double? in
            guard point.performanceSignature == last.performanceSignature else { return nil }
            switch metric {
            case .seconds: return point.topDuration
            case .load: return point.historyTopLoad
            case .reps: return Double(point.topReps)
            }
        }
        guard let best = values.max() else { return nil }
        return .init(id: progress.id, name: progress.name, metric: metric, values: Array(values.suffix(24)), best: best, date: last.date, detail: metric == .load ? "\(last.topReps) reps" : "")
    }
}

/// A standing record and the record it replaced, if both were measured the same way.
nonisolated struct RecordStep {
    let record: StandingRecord
    let previous: ExerciseProgressPoint?

    init?(_ progress: ExerciseProgress) {
        guard let record = StandingRecord(progress) else { return nil }
        self.record = record
        previous = progress.points.last {
            $0.isStrengthPR && $0.date < record.date && $0.performanceSignature == record.point.performanceSignature
        }
    }

    /// Records from one workout share a date. One that beat an earlier result comes first.
    var recency: (Date, Int, String) {
        (record.date, previous == nil ? 0 : 1, record.id)
    }
}

nonisolated extension AnalyticsAccumulator {
    /// Trained days inside the widgets' history window, oldest first.
    func trainingDays(now: Date, calendar: Calendar = .current) -> [TrainingBoard.Day] {
        let today = calendar.startOfDay(for: now)
        guard let start = calendar.date(byAdding: .day, value: -TrainingBoard.historyDays, to: today) else { return [] }
        var days: [Date: (workouts: Int, sets: [String: Int])] = [:]
        for session in sessions where session.isCompleted && session.date >= start && session.date <= now {
            let day = calendar.startOfDay(for: session.date)
            days[day, default: (0, [:])].workouts += 1
            for replay in session.exercises {
                let count = replay.exercise.sets.count(where: \.isCompleted)
                if count > 0 {
                    days[day, default: (0, [:])].sets[replay.exercise.group.displayName, default: 0] += count
                }
            }
        }
        return days.sorted { $0.key < $1.key }.map { TrainingBoard.Day(date: $0.key, workouts: $0.value.workouts, sets: $0.value.sets) }
    }
}
