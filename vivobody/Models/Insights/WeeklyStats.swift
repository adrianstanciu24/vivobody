//
//  WeeklyStats.swift
//  vivobody
//
//  Computes "this week vs last week" rollups across an archive of
//  WorkoutSessions. Training programs naturally slice into weeks, so
//  this is the most legible cadence for a "are you doing the work?"
//  glance card.
//
//  Week boundaries follow the user's locale Calendar — for most US
//  users Sunday-starting, for most European users Monday-starting.
//  ISO weeks could be cleaner across regions but matching the rest
//  of the OS's expectations beats consistency-for-consistency's-sake.
//

import Foundation

/// One week's rollup of training totals. Volume is canonical lb so
/// the display layer can route it through `WeightFormatter`.
struct WeeklyTotals: Hashable {
    var workouts: Int = 0
    var sets: Int = 0
    var volume: Double = 0
    var volumeAvailability: ComparableTonnageAvailability = .complete

    static let zero = WeeklyTotals()

    mutating func add(_ session: WorkoutSession) {
        workouts += 1
        sets += session.totalSets
        let merged = ComparableTonnageSummary(
            knownSubtotal: volume,
            availability: volumeAvailability
        ).merging(session.comparableTonnageSummary)
        volume = merged.knownSubtotal
        volumeAvailability = merged.availability
    }
}

/// Pair of weekly totals — current week + the immediately prior
/// calendar week. The detail-screen UX needs both side-by-side to
/// render direction-of-change indicators.
struct WeeklyComparison: Hashable {
    let thisWeek: WeeklyTotals
    let lastWeek: WeeklyTotals

    /// This week's volume as a fraction of last week's. The current
    /// week is still in progress, so present this as progress toward
    /// last week ("62% so far"), never as a week-over-week change.
    /// Nil when either week's volume is incomplete or last week is empty.
    var volumeShareOfLastWeek: Double? {
        guard thisWeek.volumeAvailability == .complete,
              lastWeek.volumeAvailability == .complete,
              lastWeek.volume > 0
        else { return nil }
        return thisWeek.volume / lastWeek.volume
    }

    /// Convenience: was anything logged at all in either window?
    /// Empty state on the Me-tab card defers to this so a brand-new
    /// user doesn't see a "0 vs 0" row with confusing arrows.
    var hasAnyActivity: Bool {
        thisWeek.workouts > 0 || lastWeek.workouts > 0
    }
}

// MARK: - Aggregation

extension [WorkoutSession] {
    /// Slice the archive into the current and prior calendar weeks
    /// (relative to `now`) and roll each into a `WeeklyTotals`. Only
    /// archived sessions (with `completedAt != nil`) contribute —
    /// in-flight sessions don't count until they're saved.
    func weeklyComparison(
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> WeeklyComparison {
        guard
            let thisWeekRange = calendar.dateInterval(of: .weekOfYear, for: now),
            let lastWeekStart = calendar.date(byAdding: .weekOfYear, value: -1, to: thisWeekRange.start),
            let lastWeekRange = calendar.dateInterval(of: .weekOfYear, for: lastWeekStart)
        else {
            return WeeklyComparison(thisWeek: .zero, lastWeek: .zero)
        }

        var thisWeek = WeeklyTotals.zero
        var lastWeek = WeeklyTotals.zero

        for session in self {
            guard let completed = session.completedAt else { continue }
            if thisWeekRange.contains(completed) {
                thisWeek.add(session)
            } else if lastWeekRange.contains(completed) {
                lastWeek.add(session)
            }
        }

        return WeeklyComparison(thisWeek: thisWeek, lastWeek: lastWeek)
    }

    /// The start of each calendar day on which a session in the array happened.
    func trainingDays(calendar: Calendar = .current) -> Set<Date> {
        Set(map { calendar.startOfDay(for: $0.date) })
    }

    /// The start of each calendar day on which a session in `prSessionIDs`
    /// happened.
    func prDays(prSessionIDs: Set<UUID>, calendar: Calendar = .current) -> Set<Date> {
        Set(filter { prSessionIDs.contains($0.id) }.map { calendar.startOfDay(for: $0.date) })
    }
}
