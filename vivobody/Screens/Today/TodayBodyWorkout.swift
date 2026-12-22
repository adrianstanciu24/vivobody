//
//  TodayBodyWorkout.swift
//  vivobody
//
//  One read-only workout for the live figure. Archived sessions have no
//  template link, so their muscle roles come from logged rows.
//

import Foundation

struct TodayBodyWorkout {
    enum Phase: String {
        case planned = "Up next"
        case active = "In progress"
        case completed = "Completed"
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
        phase == .completed
    }

    func setLabel(_ sets: Int) -> String {
        CountLabel.string(sets, logged ? "logged set" : "planned set")
    }

    func involvement(at index: Int?) -> Muscle.Involvement {
        if let index, movements.indices.contains(index) {
            return movements[index].involvement
        }
        return Muscle.Involvement(contributions: movements.flatMap(\.involvement.contributions))
    }

    init(
        upNext: UpNext, active: WorkoutSession?, latest: WorkoutSession?,
        templates: [WorkoutTemplate], restSeconds: Int
    ) {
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

        if let latest, Calendar.current.isDateInToday(latest.date) {
            let routine = latest.routineName ?? Self.legacyRoutine(for: latest, templates: templates, upNext: upNext)
            self = Self(archive: latest, routine: routine)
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
            phase = .empty
            name = "No routine today"
            movements = []
        }
    }

    private init(archive: WorkoutSession, routine: String?) {
        phase = .completed
        movements = archive.orderedExercises.compactMap { exercise in
            let count = exercise.sets.count(where: \.isCompleted)
            guard count > 0 else { return nil }
            return Movement(id: exercise.id, name: exercise.name, sets: count, involvement: exercise.muscleInvolvement)
        }
        if let routine, !routine.isEmpty {
            name = routine
        } else {
            name = archive.distinctMuscleGroupsInOrder.workoutTitle
        }
    }

    private static func legacyRoutine(
        for session: WorkoutSession, templates: [WorkoutTemplate], upNext: UpNext
    ) -> String? {
        let logged = Set(session.orderedExercises
            .filter { $0.sets.contains(where: \.isCompleted) }
            .map { $0.catalogID ?? $0.name })
        guard !logged.isEmpty else { return nil }
        var bestScore = 0.0
        var name: String?
        for template in templates {
            let planned = Set(template.orderedExercises.map { $0.catalogID ?? $0.name })
            let matches = planned.intersection(logged).count
            guard matches > 0, matches * 2 >= planned.count else { continue }
            if matches * 2 < logged.count {
                guard case let .scheduled(scheduled, _, _) = upNext.kind, scheduled.id == template.id else { continue }
            }
            let score = Double(matches) / Double(planned.union(logged).count)
            if score > bestScore {
                bestScore = score
                name = template.name
            } else if score == bestScore {
                name = nil
            }
        }
        return name
    }
}
