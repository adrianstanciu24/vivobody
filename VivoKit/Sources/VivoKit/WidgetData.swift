//
//  WidgetData.swift
//  vivobody
//
//  Codable snapshots exchanged through the App Group. The app writes
//  these plain value payloads from SwiftData; WidgetKit and ActivityKit
//  read them without importing the app target or persistence models.
//

import Foundation

public nonisolated enum WidgetShared {
    public static let appGroup = "group.astanciu.vivobody.shared"
    public static let upNextKind = "vivobody.upNext"
    public static let consistencyKind = "vivobody.consistency"
    public static let recoveryKind = "vivobody.signature"
    public static let boardKey = "widgets.board.snapshot"
    public static let quickKind = "vivobody.quick"
    public static let exerciseKind = "vivobody.exercise"
    public static let weekKind = "vivobody.strength"
    public static let recordKind = "vivobody.record"
    public static let printKind = "vivobody.print"
    public static let activeWorkoutKind = "vivobody.activeWorkout"
    public static let startWorkoutControlKind = "vivobody.startWorkoutControl"
    public static let upNextSnapshotKey = "widgets.upNext.snapshot"
    public static let consistencySnapshotKey = "widgets.consistency.snapshot"
    public static let signatureSnapshotKey = "widgets.signature.snapshot"
    public static let trainingLoadSnapshotKey = "widgets.trainingLoad.snapshot"
    public static let activeWorkoutSnapshotKey = "widgets.activeWorkout.snapshot"
    public static let weightUnitKey = "settings.weightUnit"
    /// Keys from the retired App Group intent handoff, template-name list,
    /// Pro entitlement mirror, and appearance mirror. Nothing reads them; the
    /// app deletes them at launch.
    public static let retiredKeys = [
        signatureSnapshotKey, trainingLoadSnapshotKey, upNextSnapshotKey,
        "widgets.intent.startWorkoutRequestedAt",
        "widgets.intent.completeSetRequestedAt",
        "widgets.intent.startTemplateId",
        "widgets.templates.snapshot",
        "settings.proUnlocked",
        "settings.appearance",
    ]
}

// MARK: - Artwork

/// Images the app draws for one person, which the extension cannot draw
/// itself. A snapshot names the file it was published with, so a widget never
/// pairs new numbers with an old picture.
public nonisolated enum WidgetArtwork {
    public static var folder: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: WidgetShared.appGroup)?
            .appendingPathComponent("WidgetArtwork", isDirectory: true)
    }

    public static func url(_ name: String) -> URL? {
        folder?.appendingPathComponent(name, isDirectory: false)
    }
}

// MARK: - Versioned envelope

/// Wraps every widget snapshot written to the App Group so future
/// shape changes can be detected at decode time instead of silently
/// failing. The writer stamps `version` with the current schema
/// version; the reader checks it before extracting `payload`. Old
/// unversioned data (written before the envelope existed) is handled
/// by `WidgetSnapshotCodec.decode` which falls back to a raw decode.
public struct VersionedSnapshot<T: Codable>: Codable {
    public var version: Int
    public var payload: T

    public init(version: Int, payload: T) {
        self.version = version
        self.payload = payload
    }
}

/// Current snapshot contract version. Bump when a snapshot's fields or
/// their meaning changes so the reader can reject stale data instead
/// of presenting an obsolete interpretation.
public nonisolated enum WidgetSnapshotVersion {
    /// Snapshot payload contract version.
    public static let current = 8
}

/// Encode/decode helpers that wrap payloads in a `VersionedSnapshot`
/// envelope. On decode, tries the versioned envelope first and falls
/// back to a raw decode for backward compatibility with data written
/// before versioning was introduced.
public nonisolated enum WidgetSnapshotCodec {
    public static func encode(_ value: some Codable) -> Data? {
        let envelope = VersionedSnapshot(version: WidgetSnapshotVersion.current, payload: value)
        return try? JSONEncoder().encode(envelope)
    }

    public static func decode<T: Codable>(_: T.Type, from data: Data?) -> T? {
        guard let data else { return nil }
        if let envelope = try? JSONDecoder().decode(VersionedSnapshot<T>.self, from: data) {
            guard envelope.version == WidgetSnapshotVersion.current else { return nil }
            return envelope.payload
        }
        // Fall back to unversioned data (pre-versioning writes).
        return try? JSONDecoder().decode(T.self, from: data)
    }

    /// Widget-facing convenience that makes the empty-state behavior part of
    /// the shared, unit-tested contract for missing or rejected payloads.
    public static func decode<T: Codable>(
        _ type: T.Type,
        from data: Data?,
        fallback: T
    ) -> T {
        decode(type, from: data) ?? fallback
    }
}

public struct UpNextExerciseSnapshot: Codable, Hashable, Identifiable, Sendable {
    public var id: String {
        name + setSpec
    }

    public var name: String
    public var setSpec: String

    public var previous: String?
    public init(name: String, setSpec: String, previous: String? = nil) {
        self.previous = previous
        self.name = name
        self.setSpec = setSpec
    }
}

public struct ConsistencySnapshot: Codable, Hashable, Sendable {
    public var weeks: [[ConsistencyDaySnapshot]]
    public var sessionsPerWeek: Double
    public var weekStreak: Int
    public var averageRIR: Double?
    public var daysTrained: Int
    public var weeklyVolume: [Int]

    public init(
        weeks: [[ConsistencyDaySnapshot]],
        sessionsPerWeek: Double,
        weekStreak: Int,
        averageRIR: Double?,
        daysTrained: Int,
        weeklyVolume: [Int]
    ) {
        self.weeks = weeks
        self.sessionsPerWeek = sessionsPerWeek
        self.weekStreak = weekStreak
        self.averageRIR = averageRIR
        self.daysTrained = daysTrained
        self.weeklyVolume = weeklyVolume
    }

    public static let placeholder = ConsistencySnapshot(
        weeks: WidgetSampleData.consistencyWeeks,
        sessionsPerWeek: 2.5,
        weekStreak: 3,
        averageRIR: 2.1,
        daysTrained: 38,
        weeklyVolume: [8, 12, 9, 15, 18, 11, 13, 16, 20, 18, 17, 22, 12, 14, 19, 24, 21, 16, 13, 20, 23, 18, 25, 22, 17, 19]
    )

    public static let empty = ConsistencySnapshot(
        weeks: WidgetSampleData.emptyWeeks,
        sessionsPerWeek: 0,
        weekStreak: 0,
        averageRIR: nil,
        daysTrained: 0,
        weeklyVolume: Array(repeating: 0, count: 26)
    )
}

public struct ConsistencyDaySnapshot: Codable, Hashable, Identifiable, Sendable {
    public var id: String {
        date.timeIntervalSinceReferenceDate.description
    }

    public var date: Date
    public var level: Int
    public var isInRange: Bool
    public var isToday: Bool

    public init(date: Date, level: Int, isInRange: Bool, isToday: Bool) {
        self.date = date
        self.level = level
        self.isInRange = isInRange
        self.isToday = isToday
    }
}

public struct ActiveWorkoutSnapshot: Codable, Hashable, Sendable {
    public var isActive: Bool
    public var exerciseName: String?
    public var exerciseIndex: Int
    public var totalExercises: Int
    public var setNumber: Int
    public var plannedSets: Int
    public var setSpec: String?
    public var isResting: Bool
    public var restEndsAt: Date?
    public var restDuration: TimeInterval
    public var totalVolume: Double
    public var totalSetsCompleted: Int

    public init(
        isActive: Bool,
        exerciseName: String?,
        exerciseIndex: Int,
        totalExercises: Int,
        setNumber: Int,
        plannedSets: Int,
        setSpec: String?,
        isResting: Bool,
        restEndsAt: Date?,
        restDuration: TimeInterval,
        totalVolume: Double,
        totalSetsCompleted: Int
    ) {
        self.isActive = isActive
        self.exerciseName = exerciseName
        self.exerciseIndex = exerciseIndex
        self.totalExercises = totalExercises
        self.setNumber = setNumber
        self.plannedSets = plannedSets
        self.setSpec = setSpec
        self.isResting = isResting
        self.restEndsAt = restEndsAt
        self.restDuration = restDuration
        self.totalVolume = totalVolume
        self.totalSetsCompleted = totalSetsCompleted
    }

    public static let placeholder = ActiveWorkoutSnapshot(
        isActive: true,
        exerciseName: "Barbell Bench Press",
        exerciseIndex: 0,
        totalExercises: 4,
        setNumber: 3,
        plannedSets: 5,
        setSpec: "225 × 5",
        isResting: true,
        restEndsAt: Date().addingTimeInterval(83),
        restDuration: 120,
        totalVolume: 8420,
        totalSetsCompleted: 12
    )

    public static let empty = ActiveWorkoutSnapshot(
        isActive: false,
        exerciseName: nil,
        exerciseIndex: 0,
        totalExercises: 0,
        setNumber: 0,
        plannedSets: 0,
        setSpec: nil,
        isResting: false,
        restEndsAt: nil,
        restDuration: 0,
        totalVolume: 0,
        totalSetsCompleted: 0
    )
}

public enum WidgetSampleData {
    public static var consistencyWeeks: [[ConsistencyDaySnapshot]] {
        makeWeeks(active: true)
    }

    public static var emptyWeeks: [[ConsistencyDaySnapshot]] {
        makeWeeks(active: false)
    }

    private static func makeWeeks(active: Bool) -> [[ConsistencyDaySnapshot]] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let currentWeekStart = calendar.dateInterval(of: .weekOfYear, for: today)?.start ?? today
        let start = calendar.date(byAdding: .day, value: -7 * 25, to: currentWeekStart) ?? today

        return (0 ..< 26).map { week in
            (0 ..< 7).map { day in
                let date = calendar.date(byAdding: .day, value: week * 7 + day, to: start) ?? today
                let level = active && date <= today && (week + day) % 3 == 0 ? ((week + day) % 4) + 1 : 0
                return ConsistencyDaySnapshot(
                    date: date,
                    level: level,
                    isInRange: date <= today,
                    isToday: calendar.isDate(date, inSameDayAs: today)
                )
            }
        }
    }
}
