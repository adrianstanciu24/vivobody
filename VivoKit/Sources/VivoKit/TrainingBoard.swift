//
//  TrainingBoard.swift
//  vivobody
//
//  Value snapshot shared by the workout, muscle, weekly, record and configurable widgets.
//

import Foundation

public struct TrainingBoard: Codable, Sendable {
    /// Files in `WidgetArtwork` that show one workout's muscles on the body.
    public struct Figure: Codable, Sendable {
        public let portrait: String
        public let close: String
        public init(portrait: String, close: String) {
            self.portrait = portrait
            self.close = close
        }
    }

    /// The latest workout, once it is complete.
    public struct Finished: Codable, Sendable {
        public let date: Date
        public let figure: Figure
        public init(date: Date, figure: Figure) {
            self.date = date
            self.figure = figure
        }
    }

    public struct Routine: Codable, Sendable, Identifiable {
        public let id: UUID
        public let name: String
        public let weekdays: [Int]
        public let groups: [String]
        public let minutes: Int?
        public let exercises: [UpNextExerciseSnapshot]
        public var figure: Figure?
        public init(id: UUID, name: String, weekdays: [Int], groups: [String], minutes: Int?, exercises: [UpNextExerciseSnapshot]) {
            self.id = id
            self.name = name
            self.weekdays = weekdays
            self.groups = groups
            self.minutes = minutes
            self.exercises = exercises
        }
    }

    public struct Lift: Codable, Sendable, Identifiable {
        public enum Metric: String, Codable, Sendable { case load, reps, seconds }
        public let id: String
        public let name: String
        public let metric: Metric
        public let values: [Double]
        public let best: Double
        public let date: Date
        public let detail: String
        public init(id: String, name: String, metric: Metric, values: [Double], best: Double, date: Date, detail: String) {
            self.id = id
            self.name = name
            self.metric = metric
            self.values = values
            self.best = best
            self.date = date
            self.detail = detail
        }

        public func label(_ value: Double, unit: WidgetWeightUnit) -> String {
            switch metric {
            case .load: SharedWeightFormatter.string(value, unit: unit)
            case .reps: "\(Int(value)) reps"
            case .seconds: "\(Int(value))s"
            }
        }
    }

    /// One calendar day with at least one workout.
    public struct Day: Codable, Sendable {
        public let date: Date
        public let workouts: Int
        /// Completed sets by the main muscle group of each exercise.
        public let sets: [String: Int]
        public init(date: Date, workouts: Int, sets: [String: Int]) {
            self.date = date
            self.workouts = workouts
            self.sets = sets
        }

        public var total: Int {
            sets.values.reduce(0, +)
        }
    }

    /// The latest personal record, already formatted in the chosen unit.
    public struct Record: Codable, Sendable {
        public let name: String
        public let value: String
        public let detail: String
        public let gain: String?
        public let date: Date
        /// File in `WidgetArtwork`. Custom exercises have none.
        public var still: String?
        public init(name: String, value: String, detail: String, gain: String?, date: Date, still: String? = nil) {
            self.name = name
            self.value = value
            self.detail = detail
            self.gain = gain
            self.date = date
            self.still = still
        }
    }

    /// Lifetime totals beside the training print.
    public struct Lifetime: Codable, Sendable {
        public let workouts: Int
        public let since: Date
        public let angle: Double
        /// File in `WidgetArtwork`.
        public var print: String?
        public init(workouts: Int, since: Date, angle: Double, print: String? = nil) {
            self.workouts = workouts
            self.since = since
            self.angle = angle
            self.print = print
        }
    }

    /// How far back `days` reaches: twelve full weeks before the current one.
    public static let historyDays = 91

    public var routines: [Routine] = []
    public var lifts: [Lift] = []
    public var lastTrained: [String: Date] = [:]
    public var days: [Day] = []
    public var record: Record?
    public var lifetime: Lifetime?
    public var lastWorkout: Date?
    public var finished: Finished?
    public var easeOff = false
    public init() {}
    public static var current: Self {
        WidgetSnapshotCodec.decode(Self.self, from: UserDefaults(suiteName: WidgetShared.appGroup)?.data(forKey: WidgetShared.boardKey), fallback: Self())
    }

    /// Folder in the extension's asset catalog that holds the gallery's artwork.
    public static let sampleArtwork = "Sample/"

    public static var sample: Self {
        var board = Self()
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        board.lastWorkout = calendar.date(byAdding: .day, value: -1, to: today)
        let plans = [["Chest": 9, "Shoulders": 5, "Arms": 3], ["Back": 10, "Arms": 5, "Core": 2], ["Legs": 13, "Core": 3]]
        for age in 1 ..< historyDays where age % 7 != 0 && age % 7 != 3 && age % 7 != 5 {
            guard let date = calendar.date(byAdding: .day, value: -age, to: today) else { continue }
            let extra = (age / 7 * 5) % 6
            board.days.append(Day(date: date, workouts: 1, sets: plans[age % 3].mapValues { $0 + ($0 > 5 ? extra : 0) }))
        }
        board.record = Record(name: "Bent-Over Row", value: "138", detail: "lb × 5", gain: "+5 lb",
                              date: calendar.date(byAdding: .day, value: -2, to: today) ?? today, still: sampleArtwork + "Still")
        board.lifetime = Lifetime(workouts: 417, since: calendar.date(byAdding: .year, value: -2, to: today) ?? today, angle: 16, print: sampleArtwork + "Print")
        board.routines = [("Pull Day", ["Back", "Arms"]), ("Lower Body", ["Legs", "Core"]), ("Push Day", ["Chest", "Shoulders", "Arms"])].enumerated().map { index, plan in
            Routine(id: UUID(), name: plan.0, weekdays: [(calendar.component(.weekday, from: today) - 1 + index * 2) % 7 + 1], groups: plan.1, minutes: 42, exercises: [
                .init(name: "Barbell Bent-Over Row", setSpec: "3 × 8", previous: "8 reps"),
                .init(name: "Lat Pulldown", setSpec: "3 × 8", previous: "7 reps"),
                .init(name: "Cable Row", setSpec: "3 × 10", previous: "10 reps"),
                .init(name: "Biceps Curl", setSpec: "3 × 12", previous: "11 reps"),
            ])
        }
        board.lifts = [Lift(id: "bench", name: "Barbell Bench Press", metric: .load, values: [105, 110, 105, 115, 125, 120, 125, 135], best: 135, date: today, detail: "8 reps")]
        board.lastTrained = ["Chest": 2, "Back": 1, "Shoulders": 2, "Arms": 1, "Core": 1, "Legs": 6].compactMapValues {
            calendar.date(byAdding: .day, value: -$0, to: today)
        }
        return board
    }
}
