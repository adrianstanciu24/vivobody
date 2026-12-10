//
//  BodyWeightMutationBoundary.swift
//  vivobody
//
//  Transaction boundary for logging, editing, and deleting body-weight
//  entries. A logged weight also corrects the snapshot of workouts started
//  that day, so each operation commits that pair once through saveOrRollback;
//  analytics, widgets, and active-session side effects follow the commit.
//

import Foundation
import SwiftData

@MainActor
struct BodyWeightMutationBoundary {
    let context: ModelContext
    var analytics: SessionAnalytics?

    /// Log a weigh-in, overwriting `sameDayEntry` when the day already has one.
    func log(weight: Double, on date: Date, overwriting sameDayEntry: BodyWeightEntry?) throws {
        if let sameDayEntry {
            sameDayEntry.weight = weight
            sameDayEntry.date = date
        } else {
            context.insert(BodyWeightEntry(date: date, weight: weight))
        }
        try commitWeight(weight, on: date)
    }

    /// Move an entry to a new weight and date. When the date already holds
    /// `mergeTarget`, that entry takes the values and `entry` is deleted.
    func edit(
        _ entry: BodyWeightEntry,
        weight: Double,
        date: Date,
        mergingInto mergeTarget: BodyWeightEntry? = nil
    ) throws {
        if let mergeTarget {
            mergeTarget.weight = weight
            mergeTarget.date = date
            context.delete(entry)
        } else {
            entry.weight = weight
            entry.date = date
        }
        try commitWeight(weight, on: date)
    }

    /// Delete an entry. Workouts keep the body weight they started with.
    func delete(_ entry: BodyWeightEntry) throws {
        context.delete(entry)
        try context.saveOrRollback()
        WidgetSnapshotWriter.writeAll(in: context)
    }

    private func commitWeight(_ weight: Double, on date: Date) throws {
        let synchronizedSessions: [WorkoutSession]
        do {
            synchronizedSessions = try BodyWeightSessionSynchronizer.apply(
                weight: weight,
                on: date,
                in: context
            )
            try context.saveOrRollback()
        } catch {
            // The synchronizer's fetch can fail before saveOrRollback runs.
            context.rollback()
            throw error
        }
        analytics?.invalidate()
        WidgetSnapshotWriter.writeAll(in: context)
        for session in synchronizedSessions where session.completedAt == nil {
            SessionSideEffects.handle(.updated, session: session, in: context)
        }
    }
}
