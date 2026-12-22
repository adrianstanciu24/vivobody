//
//  BoardReading.swift
//  vivobody
//
//  Questions the plates ask of the board for the day they are shown on, so a
//  widget stays right at midnight while the app sleeps.
//

import Foundation
import VivoKit

struct TrainingWeek {
    let start: Date
    var workouts = 0
    var sets = 0
}

struct TodayPlan {
    enum State { case train, rest, done, open }
    let state: State
    let routine: TrainingBoard.Routine?
    let daysAway: Int
    /// The muscle group to light on the figure, when there is one.
    let group: String?
    /// The app's own picture of the workout behind `group`.
    var figure: TrainingBoard.Figure?

    var word: String {
        switch state {
        case .train: group ?? "Train"
        case .rest: "Rest"
        case .done: "Done"
        case .open: "Train"
        }
    }

    func day(from date: Date, calendar: Calendar = .current) -> String {
        guard daysAway > 0, let next = calendar.date(byAdding: .day, value: daysAway, to: date) else { return String(localized: "Today") }
        // The same weekday would read as today.
        if daysAway > 6 {
            return String(localized: "next week")
        }
        return next.formatted(.dateTime.weekday(.abbreviated))
    }

    var start: URL? {
        URL(string: "vivobody://start/" + (routine?.id.uuidString ?? "blank"))
    }
}

extension TrainingBoard {
    static let muscleGroups = ["Chest", "Back", "Shoulders", "Arms", "Core", "Legs"]

    func next(on date: Date, calendar: Calendar = .current) -> (Routine, Int)? {
        let weekday = calendar.component(.weekday, from: date)
        for offset in 0 ..< 7 {
            if let routine = routines.first(where: { $0.weekdays.contains((weekday - 1 + offset) % 7 + 1) }) {
                return (routine, offset)
            }
        }
        return nil
    }

    func plan(on date: Date, calendar: Calendar = .current) -> TodayPlan {
        let today = days.first { calendar.isDate($0.date, inSameDayAs: date) }
        if let today {
            let tomorrow = calendar.date(byAdding: .day, value: 1, to: date) ?? date
            let next = next(on: tomorrow, calendar: calendar)
            return TodayPlan(state: .done, routine: next?.0, daysAway: next.map { $0.1 + 1 } ?? 0, group: Self.lead(today.sets),
                             figure: finished.flatMap { calendar.isDate($0.date, inSameDayAs: date) ? $0.figure : nil })
        }
        guard let next = next(on: date, calendar: calendar) else {
            return TodayPlan(state: .open, routine: nil, daysAway: 0, group: nil)
        }
        return TodayPlan(state: next.1 == 0 ? .train : .rest, routine: next.0, daysAway: next.1,
                         group: next.1 == 0 ? next.0.groups.first(where: Self.muscleGroups.contains) : nil,
                         figure: next.1 == 0 ? next.0.figure : nil)
    }

    private static func lead(_ sets: [String: Int]) -> String? {
        muscleGroups.filter { (sets[$0] ?? 0) > 0 }.max { (sets[$0] ?? 0) < (sets[$1] ?? 0) }
    }

    /// Calendar weeks, oldest first. The last one contains `date`.
    func weeks(_ count: Int, ending date: Date, calendar: Calendar = .current) -> [TrainingWeek] {
        guard let current = calendar.dateInterval(of: .weekOfYear, for: date)?.start else { return [] }
        var weeks = (0 ..< count).compactMap { index in
            calendar.date(byAdding: .weekOfYear, value: index - count + 1, to: current).map { TrainingWeek(start: $0) }
        }
        for day in days where day.date <= date {
            guard let index = weeks.lastIndex(where: { $0.start <= day.date }) else { continue }
            weeks[index].workouts += day.workouts
            weeks[index].sets += day.total
        }
        return weeks
    }

    /// Completed sets by muscle group over the seven days that end on `date`.
    func recentSets(ending date: Date, calendar: Calendar = .current) -> [String: Int] {
        let today = calendar.startOfDay(for: date)
        guard let first = calendar.date(byAdding: .day, value: -6, to: today) else { return [:] }
        return days.filter { $0.date >= first && $0.date <= date }.reduce(into: [:]) { total, day in
            total.merge(day.sets, uniquingKeysWith: +)
        }
    }

    /// The muscle group left alone the longest.
    func longestRested(on date: Date, calendar: Calendar = .current) -> (group: String, days: Int)? {
        let today = calendar.startOfDay(for: date)
        return Self.muscleGroups.compactMap { group in
            lastTrained[group].map { last in
                (group, max(0, calendar.dateComponents([.day], from: calendar.startOfDay(for: last), to: today).day ?? 0))
            }
        }.max { $0.1 < $1.1 }
    }
}
