//
//  DebugArchivedHistorySeeder.swift
//  vivobody
//
//  Idempotent archived-workout fixtures with deterministic relative dates and
//  fixed durations for History, Today, Exercise Detail, and body-map evidence.
//

import Foundation
import SwiftData
import VivoKit

#if DEBUG

    @MainActor
    enum DebugArchivedHistorySeeder {
        static func handle(
            _ step: DebugLaunchStep,
            in context: ModelContext
        ) -> Bool {
            switch step {
            case .singleExerciseHistory:
                seedSingleExercise(in: context)
            case .weeklyVolume:
                DebugWeeklyVolumeSeeder.seed(in: context)
            default:
                return false
            }
            return true
        }

        static func seedGeneral(
            in context: ModelContext,
            now: Date = Date(),
            calendar: Calendar = .current
        ) {
            guard !hasArchivedSessions(in: context) else { return }

            // Today stays relative so all three workouts are already complete.
            // Older dates anchor at 18:00, keeping their completion on the
            // requested calendar day even when verification launches at 23:59.
            let plans: [(daysAgo: Int, todayHoursAgo: Int, groups: [MuscleGroup])] = [
                (0, 1, [.chest, .back, .shoulders, .legs]),
                (0, 2, [.chest, .back, .shoulders, .legs]),
                (0, 3, [.chest, .back, .shoulders, .legs]),
                (1, 0, [.arms, .core]),
                (2, 0, [.chest, .shoulders]),
                (3, 0, [.legs]),
                (5, 0, [.back, .arms]),
                (8, 0, [.chest, .back, .legs]),
                (14, 0, [.shoulders, .arms]),
                (28, 0, [.legs, .core]),
            ]

            for (index, plan) in plans.enumerated() {
                guard let startedAt = generalStartDate(
                    daysAgo: plan.daysAgo,
                    todayHoursAgo: plan.todayHoursAgo,
                    now: now,
                    calendar: calendar
                ) else { continue }

                let overloadStep = Double(plans.count - 1 - index) * 2.5
                let exercises = plan.groups.enumerated().map { exerciseIndex, group in
                    let template = templateExercise(for: group)
                    let exercise = debugCatalogExercise(
                        named: template.name,
                        plannedSets: 3,
                        plannedReps: 8,
                        plannedWeight: template.weight + overloadStep,
                        sortOrder: exerciseIndex
                    )
                    exercise.sets.forEach { $0.isCompleted = true }
                    return exercise
                }

                let session = WorkoutSession(
                    exercises: exercises,
                    restDuration: 90,
                    startedAt: startedAt
                )
                session.completedAt = startedAt.addingTimeInterval(45 * 60)
                context.insert(session)
            }
            try? context.saveOrRollback()
        }

        /// One archived point for Exercise Detail's intentional pre-trend state.
        private static func seedSingleExercise(
            in context: ModelContext,
            now: Date = Date()
        ) {
            guard !hasArchivedSessions(in: context) else { return }

            let exercise = debugCatalogExercise(
                named: "Flat Dumbbell Fly",
                plannedSets: 1,
                plannedReps: 12,
                plannedWeight: 65 * WeightUnit.lbPerKg,
                sortOrder: 0
            )
            exercise.sets.first?.isCompleted = true
            let completedAt = now.addingTimeInterval(-15 * 60)
            let session = WorkoutSession(
                exercises: [exercise],
                restDuration: 90,
                startedAt: completedAt.addingTimeInterval(-35 * 60)
            )
            session.completedAt = completedAt
            context.insert(session)
            try? context.saveOrRollback()
        }

        private static func generalStartDate(
            daysAgo: Int,
            todayHoursAgo: Int,
            now: Date,
            calendar: Calendar
        ) -> Date? {
            if daysAgo == 0 {
                return calendar.date(byAdding: .hour, value: -todayHoursAgo, to: now)
            }
            return anchoredStartDate(daysAgo: daysAgo, now: now, calendar: calendar)
        }

        private static func anchoredStartDate(
            daysAgo: Int,
            now: Date,
            calendar: Calendar
        ) -> Date? {
            let today = calendar.startOfDay(for: now)
            guard let day = calendar.date(byAdding: .day, value: -daysAgo, to: today)
            else { return nil }
            return calendar.date(bySettingHour: 18, minute: 0, second: 0, of: day)
        }

        private static func hasArchivedSessions(in context: ModelContext) -> Bool {
            let sessions = (try? context.fetch(FetchDescriptor<WorkoutSession>(
                predicate: #Predicate { $0.completedAt != nil }
            ))) ?? []
            return !sessions.isEmpty
        }

        private static func templateExercise(
            for group: MuscleGroup
        ) -> (name: String, weight: Double) {
            switch group {
            case .chest: ("Barbell Bench Press", 135)
            case .back: ("Barbell Bent-Over Row", 115)
            case .shoulders: ("Seated Dumbbell Overhead Press", 95)
            case .legs: ("Barbell Back Squat", 185)
            case .arms: ("Supinated Straight-Bar Cable Curl", 65)
            case .core: ("Partial Curl-Up", 0)
            }
        }
    }

#endif
