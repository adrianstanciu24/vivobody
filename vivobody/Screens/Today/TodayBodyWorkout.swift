//
//  TodayBodyWorkout.swift
//  vivobody
//
//  One read-only workout for the live figure. Archived sessions have no
//  template link, so their titles and muscle roles come from logged rows.
//

import Foundation

struct TodayBodyWorkout {
    enum Phase: String {
        case planned = "Up next"
        case active = "In progress"
        case completed = "Completed today"
        case previous = "Last trained"
        case rest = "Rest day"
        case empty = "Today"
    }

    struct Movement {
        let id: UUID
        let name: String
        let sets: Int
        let involvement: Muscle.Involvement
    }

    let phase: Phase
    let name: String
    let movements: [Movement]
    var estimate: String?
    var current: Int?

    var logged: Bool {
        phase == .completed || phase == .previous
    }

    func involvement(at index: Int?) -> Muscle.Involvement {
        if let index, movements.indices.contains(index) {
            return movements[index].involvement
        }
        return Muscle.Involvement(contributions: movements.flatMap(\.involvement.contributions))
    }

    init(upNext: UpNext, active: WorkoutSession?, latest: WorkoutSession?, restSeconds: Int) {
        if let active {
            phase = .active
            name = "Current workout"
            movements = active.orderedExercises.map {
                Movement(id: $0.id, name: $0.name, sets: $0.sets.count, involvement: $0.muscleInvolvement)
            }
            if movements.indices.contains(active.activeExerciseIndex) {
                current = active.activeExerciseIndex
            }
            return
        }

        // The pinned plan stays startable even when the portrait switches
        // to today's receipt. Never infer that the plan itself was completed.
        if let latest, Calendar.current.isDateInToday(latest.date) {
            self = Self(archive: latest, phase: .completed)
            return
        }
        switch upNext.kind {
        case let .scheduled(template, _, _):
            phase = .planned
            name = template.name
            movements = template.orderedExercises.map {
                Movement(id: $0.id, name: $0.name, sets: $0.effectiveSetCount, involvement: $0.muscleInvolvement)
            }
            estimate = TodayUpNextPresentation.durationEstimate(
                sets: movements.reduce(0) { $0 + $1.sets }, defaultRestSeconds: restSeconds
            )
        case let .rest(_, next, days, _):
            phase = .rest
            name = "Rest day"
            movements = []
            if let next {
                estimate = "\(TodayUpNextPresentation.scheduleText(daysUntil: days)) · \(next.name)"
            }
        case .unscheduled:
            if let latest {
                self = Self(archive: latest, phase: .previous)
            } else {
                phase = .empty
                name = "Training map"
                movements = []
            }
        }
    }

    private init(archive: WorkoutSession, phase: Phase) {
        self.phase = phase
        movements = archive.orderedExercises.compactMap { exercise in
            let count = exercise.sets.count(where: \.isCompleted)
            guard count > 0 else { return nil }
            return Movement(id: exercise.id, name: exercise.name, sets: count, involvement: exercise.muscleInvolvement)
        }
        name = phase == .previous
            ? archive.date.formatted(.dateTime.month(.abbreviated).day().year())
            : "Workout logged"
    }
}
