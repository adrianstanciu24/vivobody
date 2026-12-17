//  AnatomyHeatmap.swift
//  vivobody

import Foundation

nonisolated struct AnatomyHeatmap {
    enum Period: Int, CaseIterable {
        case week = 7, month = 30, quarter = 90, year = 1

        var label: String {
            self == .year ? "1 year" : "\(rawValue) days"
        }

        var shortLabel: String {
            self == .year ? "1Y" : "\(rawValue)D"
        }

        func start(before end: Date, calendar: Calendar) -> Date? {
            calendar.date(byAdding: self == .year ? .year : .day, value: -rawValue, to: end)
        }
    }

    struct Contribution: Identifiable {
        let id: String
        let name: String
        var sets: Double
    }

    struct Detail {
        var sets = 0.0
        var workouts = 0
        var previousSets = 0.0
        var exercises: [Contribution] = []
    }

    struct Snapshot {
        var sets = 0.0
        var workouts = 0
        var hasPreviousWorkouts = false
        var muscles: [Muscle: Detail] = [:]
        var channels: [String: MuscleMapChannels] = [:]
    }

    private var snapshots: [Period: Snapshot] = [:]

    subscript(period: Period) -> Snapshot {
        snapshots[period] ?? Snapshot()
    }

    init(from archive: AnalyticsAccumulator, now: Date, calendar: Calendar = .current,
         isCancelled: @Sendable () -> Bool)
    {
        guard let end = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) else { return }
        for period in Period.allCases {
            guard let start = period.start(before: end, calendar: calendar),
                  let previous = period.start(before: start, calendar: calendar) else { continue }
            var snapshot = Snapshot()
            var sources: [Muscle: [String: Contribution]] = [:]
            for session in archive.sessions.reversed() {
                guard session.date >= previous else { break }
                guard !isCancelled() else { return }
                guard session.isCompleted, session.date <= now else { continue }
                let current = session.date >= start
                if current {
                    // Compound work counts once in the total, not once per muscle.
                    snapshot.sets += session.totalSetEquivalent
                    snapshot.workouts += 1
                } else {
                    snapshot.hasPreviousWorkouts = true
                }
                var trained: Set<Muscle> = []
                for exercise in session.exercises {
                    let key = exercise.exercise.historyKey
                    for (muscle, sets) in exercise.byMuscle where sets > 0 {
                        guard current else {
                            snapshot.muscles[muscle, default: Detail()].previousSets += sets
                            continue
                        }
                        trained.insert(muscle)
                        snapshot.muscles[muscle, default: Detail()].sets += sets
                        sources[muscle, default: [:]][key, default: Contribution(id: key, name: exercise.name, sets: 0)].sets += sets
                    }
                }
                for muscle in trained {
                    snapshot.muscles[muscle]?.workouts += 1
                }
            }
            let peak = snapshot.muscles.values.map(\.sets).max() ?? 0
            for (muscle, credit) in sources {
                snapshot.muscles[muscle]?.exercises = Array(credit.values.sorted {
                    if $0.sets != $1.sets {
                        return $0.sets > $1.sets
                    }
                    return $0.name == $1.name ? $0.id < $1.id : $0.name < $1.name
                }.prefix(3))
                guard let detail = snapshot.muscles[muscle], peak > 0 else { continue }
                // Counter the renderer's square-root ramp so half the peak gets half the tint.
                let share = detail.sets / peak
                for node in muscle.nodeNames {
                    snapshot.channels[node] = MuscleMapChannels(intensity: share * share)
                }
            }
            snapshots[period] = snapshot
        }
    }
}
