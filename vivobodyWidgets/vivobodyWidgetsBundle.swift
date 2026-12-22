//
//  vivobodyWidgetsBundle.swift
//  vivobody
//
//  Widget and control registration, with midnight refreshes for calendar-based timelines.
//

import ActivityKit
import AppIntents
import SwiftUI
import VivoKit
import WidgetKit

@main
struct VivobodyWidgetsBundle: WidgetBundle {
    var body: some Widget {
        TodayWidget()
        HeatWidget()
        MonthWidget()
        SignalWidget()
        RecordWidget()
        PrintWidget()
        ExerciseWidget()
        QuickWidget()
        LastWorkoutWidget()
        ActiveWorkoutLiveActivity()
        StartWorkoutControl()
        EmptyWorkoutControl()
        FavoriteControl()
    }
}

// MARK: - Timeline plumbing

let boardProvider = SnapshotProvider(key: WidgetShared.boardKey, galleryPlaceholder: TrainingBoard.sample, empty: TrainingBoard(), refreshInterval: 86400)

struct SnapshotEntry<Snapshot>: TimelineEntry {
    let date: Date
    let snapshot: Snapshot
}

struct SnapshotProvider<Snapshot: Codable>: TimelineProvider {
    let key: String
    /// Shown only in the widget gallery (placeholder context).
    let galleryPlaceholder: Snapshot
    /// Shown on the real timeline when no snapshot has been written yet.
    let empty: Snapshot
    let refreshInterval: TimeInterval

    func placeholder(in _: Context) -> SnapshotEntry<Snapshot> {
        SnapshotEntry(date: Date(), snapshot: galleryPlaceholder)
    }

    func getSnapshot(in context: Context, completion: @escaping (SnapshotEntry<Snapshot>) -> Void) {
        completion(SnapshotEntry(date: Date(), snapshot: context.isPreview ? galleryPlaceholder : readSnapshot()))
    }

    func getTimeline(in _: Context, completion: @escaping (Timeline<SnapshotEntry<Snapshot>>) -> Void) {
        let now = Date()
        let entry = SnapshotEntry(date: now, snapshot: readSnapshot())
        let next = Calendar.current.dateInterval(of: .day, for: now)?.end ?? now.addingTimeInterval(refreshInterval)
        completion(Timeline(entries: [entry], policy: .after(next)))
    }

    private func readSnapshot() -> Snapshot {
        let data = UserDefaults(suiteName: WidgetShared.appGroup)?
            .data(forKey: key)
        return WidgetSnapshotCodec.decode(
            Snapshot.self,
            from: data,
            fallback: empty
        )
    }
}
