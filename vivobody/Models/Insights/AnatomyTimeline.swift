//
//  AnatomyTimeline.swift
//  vivobody
//
//  Daily training-attention snapshots for the Insights scrubber. Replay
//  the archive once on the analytics worker, never on a drag update.
//

import Foundation

nonisolated struct AnatomyTimeline {
    struct Contribution: Identifiable {
        let id: String
        let name: String
        let sets: Double

        static func ranksBefore(_ lhs: Self, _ rhs: Self) -> Bool {
            if lhs.sets != rhs.sets {
                return lhs.sets > rhs.sets
            }
            return lhs.name == rhs.name ? lhs.id < rhs.id : lhs.name < rhs.name
        }
    }

    struct Detail {
        var band: MuscleDevelopmentBand = .noData
        var daysSinceTraining: Int?
        var dailySets = 0.0
        var fortnightSets = 0.0
        var exercises: [Contribution] = []
    }

    struct Work {
        var workouts = 0
        var sets = 0.0
    }

    struct Day {
        let date: Date
        let channels: [String: MuscleMapChannels]
        let dailySets: Double
        let fortnight: Work
        let muscles: [Muscle: Detail]

        func sets(for muscle: Muscle?) -> Double {
            guard let muscle else { return dailySets }
            return muscles[muscle]?.dailySets ?? 0
        }
    }

    private struct TrainingDay {
        var work = Work()
        var byMuscle: [Muscle: Double] = [:]
        var exercises: [AnalyticsExerciseReplay] = []
    }

    private static func details(
        recent: [TrainingDay], lastTrained: [Muscle: Int], offset: Int,
        snapshot: MuscleDevelopment.State, isCancelled: @Sendable () -> Bool
    ) -> [Muscle: Detail] {
        var sources: [Muscle: [String: Contribution]] = [:]
        for day in recent {
            for exercise in day.exercises {
                guard !isCancelled() else { return [:] }
                let key = exercise.exercise.historyKey
                for (muscle, sets) in exercise.byMuscle where sets > 0 {
                    // The archive's latest metadata may include a later rename.
                    let sum = (sources[muscle]?[key]?.sets ?? 0) + sets
                    sources[muscle, default: [:]][key] = Contribution(id: key, name: exercise.name, sets: sum)
                }
            }
        }
        var details: [Muscle: Detail] = [:]
        for (muscle, last) in lastTrained {
            let ranked = sources[muscle]?.values.sorted(by: Contribution.ranksBefore) ?? []
            details[muscle] = Detail(
                band: .resolve(snapshot.channels(muscle)),
                daysSinceTraining: offset - last,
                dailySets: recent.last?.byMuscle[muscle] ?? 0,
                fortnightSets: ranked.reduce(0) { $0 + $1.sets },
                exercises: Array(ranked.prefix(3))
            )
        }
        return details
    }

    let days: [Day]

    init(from archive: AnalyticsAccumulator, now: Date, calendar: Calendar = .current,
         isCancelled: @Sendable () -> Bool)
    {
        let today = calendar.startOfDay(for: now)
        let count = 12 * 7
        let lookback = 14
        var state = MuscleDevelopment.State()
        var sessions = archive.sessions[...]
        var recent: [TrainingDay] = []
        var lastTrained: [Muscle: Int] = [:]
        var result: [Day] = []
        result.reserveCapacity(count)

        // The first sample also needs the previous 13 days for its counters.
        // Older work still contributes to colour and last-trained dates.
        for offset in (2 - count - lookback) ... 0 {
            guard !isCancelled(),
                  let start = calendar.date(byAdding: .day, value: offset, to: today),
                  let end = calendar.date(byAdding: .day, value: 1, to: start)
            else { break }
            var day = TrainingDay()
            while let session = sessions.first, session.date < end, session.date <= now {
                if isCancelled() {
                    break
                }
                sessions.removeFirst()
                guard session.isCompleted else { continue }
                let stimulus = MuscleDevelopment.apply(session, to: &state, isCancelled: isCancelled)
                let trained = session.date >= start ? offset
                    : calendar.dateComponents([.day], from: today, to: calendar.startOfDay(for: session.date)).day
                for (muscle, sets) in stimulus where sets > 0 {
                    lastTrained[muscle] = trained
                }
                if session.date >= start {
                    day.work.workouts += 1
                    // Compound work counts once in the total, not once per muscle.
                    day.work.sets += session.totalSetEquivalent
                    day.byMuscle.merge(stimulus, uniquingKeysWith: +)
                    day.exercises.append(contentsOf: session.exercises)
                }
            }
            recent.append(day)
            guard recent.count >= lookback else { continue }
            var snapshot = state
            MuscleDevelopment.advance(&snapshot, to: min(now, end))
            result.append(Day(
                date: start, channels: snapshot.nodeChannels, dailySets: day.work.sets,
                fortnight: recent.reduce(into: Work()) {
                    $0.workouts += $1.work.workouts
                    $0.sets += $1.work.sets
                },
                muscles: Self.details(recent: recent, lastTrained: lastTrained, offset: offset,
                                      snapshot: snapshot, isCancelled: isCancelled)
            ))
            recent.removeFirst()
        }
        days = result
    }
}
