//
//  WidgetSnapshotWriter.swift
//  vivobody
//
//  App-side bridge from SwiftData to WidgetKit. Widgets never open the
//  model store; they read small Codable snapshots written into the App
//  Group whenever workout, schedule, or preference state changes.
//  Full snapshot publishes carry a persisted input fingerprint, so a
//  foreground transition only rebuilds when data, day, weight unit,
//  or snapshot schema is stale. Archive analytics are resolved
//  through SessionAnalytics' actor-backed pipeline. Snapshot values come
//  from WidgetSnapshotBuilder and App Group storage from
//  WidgetAppGroupStorage; this type schedules publishes and reloads.
//

import Foundation
import SwiftData
import VivoKit
import WidgetKit

@MainActor
enum WidgetSnapshotWriter {
    /// The app's central analytics coordinator. AppRoot wires it once
    /// before any production snapshot request; keeping a weak reference
    /// avoids giving this process-wide bridge ownership of AppState.
    private weak static var analytics: SessionAnalytics?
    private static var snapshotStore: AnalyticsSnapshotStore?

    /// Coalesces rapid successive `writeAll` calls (template edits,
    /// body-weight saves, archive changes) into a single deferred
    /// update so the main thread isn't blocked synchronously on every
    /// trigger. The 300 ms window is imperceptible to the user but
    /// prevents stacking heavy fetches + analytics + 4 widget reloads.
    private static var pendingWriteAllTask: Task<Void, Never>?

    /// Same coalescing for `writeActiveWorkout`, which fires on every
    /// set completion and rest-state change. Shorter window (200 ms)
    /// since the active-workout snapshot is lighter and more
    /// time-sensitive than the full analytics refresh.
    private static var pendingWriteActiveTask: Task<Void, Never>?

    static func configure(analytics: SessionAnalytics) {
        self.analytics = analytics
    }

    static func configure(snapshotStore: AnalyticsSnapshotStore) {
        self.snapshotStore = snapshotStore
    }

    /// Mark full-widget inputs changed after their durable save, then
    /// coalesce a publish for that exact revision.
    static func writeAll(in context: ModelContext, reload: Bool = true) {
        let revision = advanceDatasetRevision()
        scheduleWriteAll(
            in: context,
            revision: revision,
            reload: reload
        )
    }

    /// Foreground/startup path. Full analytics are skipped when the
    /// last successful publish still matches all inputs. The active
    /// workout remains a lightweight independent refresh because a
    /// suspended debounce may not have reached the App Group.
    static func writeAllIfStale(
        in context: ModelContext,
        reload: Bool = true,
        now: Date = Date()
    ) {
        let revision = datasetRevision
        let fingerprint = snapshotFingerprint(
            revision: revision,
            now: now
        )
        guard lastSnapshotFingerprint != fingerprint else {
            writeActiveWorkout(in: context, reload: reload)
            return
        }
        scheduleWriteAll(
            in: context,
            revision: revision,
            reload: reload,
            now: now
        )
    }

    private static func scheduleWriteAll(
        in context: ModelContext,
        revision: Int,
        reload: Bool,
        now: Date = Date()
    ) {
        pendingWriteAllTask?.cancel()
        pendingWriteAllTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            await writeAllNow(
                in: context,
                revision: revision,
                reload: reload,
                now: now
            )
        }
    }

    static func writeActiveWorkout(in context: ModelContext, reload: Bool = true) {
        pendingWriteActiveTask?.cancel()
        pendingWriteActiveTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(200))
            guard !Task.isCancelled else { return }
            publishActiveWorkout(in: context, reload: reload)
        }
    }

    /// Publish without the coalescing delay, for a background intent that
    /// the system can suspend as soon as it returns.
    static func writeActiveWorkoutNow(in context: ModelContext) {
        pendingWriteActiveTask?.cancel()
        pendingWriteActiveTask = nil
        publishActiveWorkout(in: context, reload: true)
    }

    private static func publishActiveWorkout(in context: ModelContext, reload: Bool) {
        let unit = WeightUnit.current
        mirrorPreferences(unit: unit)
        let writeOutcome = WidgetAppGroupStorage.write(
            WidgetSnapshotBuilder.activeWorkout(session: fetchActiveSession(in: context), unit: unit),
            key: WidgetShared.activeWorkoutSnapshotKey
        )
        AppDiagnostics.snapshotWrite(kind: "active_workout", outcome: writeOutcome.rawValue)
        guard reload, writeOutcome == .written else { return }
        WidgetCenter.shared.reloadTimelines(ofKind: WidgetShared.activeWorkoutKind)
    }

    /// Mirror the app-owned appearance setting into the App Group. Widget
    /// timelines reload only when the stored preference actually changes.
    static func writeAppearance(_ appearance: AppAppearance) {
        guard WidgetAppGroupStorage.setAppearance(appearance) else { return }
        WidgetCenter.shared.reloadTimelines(ofKind: WidgetShared.upNextKind)
        WidgetCenter.shared.reloadTimelines(ofKind: WidgetShared.consistencyKind)
        WidgetCenter.shared.reloadTimelines(ofKind: WidgetShared.signatureKind)
        WidgetCenter.shared.reloadTimelines(ofKind: WidgetShared.trainingLoadKind)
    }

    private static func writeAllNow(
        in context: ModelContext,
        revision: Int,
        reload: Bool,
        now: Date
    ) async {
        let templates = fetchTemplates(in: context)
        let active = fetchActiveSession(in: context)
        let bodyweight = fetchCurrentBodyweight(in: context)
        let unit = WeightUnit.current
        guard let analytics else { return }
        let reports: SessionAnalytics.WidgetReports
        if let current = analytics.resolvedWidgetReportsIfCurrent(now: now) {
            reports = current
        } else {
            guard
                let snapshotStore,
                let prepared = try? await snapshotStore.prepare(),
                let current = await analytics.resolvedWidgetReports(
                    for: prepared.snapshot,
                    archiveRevision: prepared.archiveRevision,
                    now: now
                )
            else { return }
            reports = current
        }
        guard !Task.isCancelled else { return }

        let latestCompletedAt = fetchLatestCompletedSession(in: context)?.completedAt
        let trainedToday = hasCompletedSession(on: now, in: context)

        mirrorPreferences(unit: unit)
        let snapshots: [(key: String, data: Data?)] = [
            (
                WidgetShared.upNextSnapshotKey,
                WidgetAppGroupStorage.encode(
                    WidgetSnapshotBuilder.upNext(
                        templates: templates,
                        trainedToday: trainedToday,
                        latestCompletedAt: latestCompletedAt,
                        unit: unit,
                        bodyweight: bodyweight,
                        load: reports.load,
                        now: now
                    )
                )
            ),
            (WidgetShared.consistencySnapshotKey, WidgetAppGroupStorage.encode(reports.consistency)),
            (WidgetShared.signatureSnapshotKey, WidgetAppGroupStorage.encode(reports.signature)),
            (WidgetShared.trainingLoadSnapshotKey, WidgetAppGroupStorage.encode(reports.trainingLoad)),
            (
                WidgetShared.activeWorkoutSnapshotKey,
                WidgetAppGroupStorage.encode(
                    WidgetSnapshotBuilder.activeWorkout(session: active, unit: unit)
                )
            ),
        ]

        guard WidgetAppGroupStorage.publish(snapshots) else {
            AppDiagnostics.snapshotWrite(kind: "all", outcome: "failure")
            return
        }
        lastSnapshotFingerprint = snapshotFingerprint(
            revision: revision,
            now: now
        )
        AppDiagnostics.snapshotWrite(kind: "all", outcome: "success")

        guard reload else { return }
        WidgetCenter.shared.reloadTimelines(ofKind: WidgetShared.upNextKind)
        WidgetCenter.shared.reloadTimelines(ofKind: WidgetShared.consistencyKind)
        WidgetCenter.shared.reloadTimelines(ofKind: WidgetShared.signatureKind)
        WidgetCenter.shared.reloadTimelines(ofKind: WidgetShared.trainingLoadKind)
        WidgetCenter.shared.reloadTimelines(ofKind: WidgetShared.activeWorkoutKind)
    }

    // MARK: - Revision

    private static var datasetRevision: Int {
        UserDefaults.standard.integer(
            forKey: SettingsKey.widgetDatasetRevision
        )
    }

    private static var lastSnapshotFingerprint: String? {
        get {
            UserDefaults.standard.string(
                forKey: SettingsKey.widgetSnapshotFingerprint
            )
        }
        set {
            UserDefaults.standard.set(
                newValue,
                forKey: SettingsKey.widgetSnapshotFingerprint
            )
        }
    }

    private static func advanceDatasetRevision() -> Int {
        let revision = datasetRevision &+ 1
        UserDefaults.standard.set(
            revision,
            forKey: SettingsKey.widgetDatasetRevision
        )
        return revision
    }

    private static func snapshotFingerprint(
        revision: Int,
        now: Date
    ) -> String {
        let day = Calendar.current.startOfDay(for: now)
            .timeIntervalSinceReferenceDate
        return [
            String(revision),
            String(day),
            WeightUnit.current.rawValue,
            String(WidgetSnapshotVersion.current),
        ].joined(separator: "|")
    }

    // MARK: - Fetching

    private static func fetchTemplates(in context: ModelContext) -> [WorkoutTemplate] {
        let descriptor = FetchDescriptor<WorkoutTemplate>(
            sortBy: [SortDescriptor(\.sortOrder)]
        )
        return (try? context.fetch(descriptor)) ?? []
    }

    private static func fetchActiveSession(in context: ModelContext) -> WorkoutSession? {
        var descriptor = FetchDescriptor<WorkoutSession>(
            predicate: #Predicate { $0.completedAt == nil },
            sortBy: [SortDescriptor(\.startedAt, order: .reverse)]
        )
        descriptor.fetchLimit = 1
        return (try? context.fetch(descriptor))?.first
    }

    private static func fetchLatestCompletedSession(
        in context: ModelContext
    ) -> WorkoutSession? {
        var descriptor = FetchDescriptor<WorkoutSession>(
            predicate: #Predicate { $0.completedAt != nil },
            sortBy: [SortDescriptor(\.completedAt, order: .reverse)]
        )
        descriptor.fetchLimit = 1
        return (try? context.fetch(descriptor))?.first
    }

    private static func hasCompletedSession(
        on date: Date,
        in context: ModelContext,
        calendar: Calendar = .current
    ) -> Bool {
        guard let interval = calendar.dateInterval(of: .day, for: date)
        else { return false }
        let start = interval.start
        let end = interval.end
        var descriptor = FetchDescriptor<WorkoutSession>(
            predicate: #Predicate {
                $0.completedAt != nil
                    && $0.completedAt! >= start
                    && $0.completedAt! < end
            }
        )
        descriptor.fetchLimit = 1
        return !((try? context.fetch(descriptor)) ?? []).isEmpty
    }

    private static func fetchCurrentBodyweight(in context: ModelContext) -> Double? {
        var descriptor = FetchDescriptor<BodyWeightEntry>(
            predicate: #Predicate { $0.weight > 0 },
            sortBy: [SortDescriptor(\.date, order: .reverse)]
        )
        descriptor.fetchLimit = 1
        return (try? context.fetch(descriptor))?.first?.weight
    }

    /// Delete App Group payloads that no release writes anymore, including
    /// the former template-name list.
    static func removeRetiredKeys() {
        WidgetAppGroupStorage.removeRetiredKeys()
    }

    /// Mirror the Pro entitlement into the App Group, and redraw the Pro
    /// widgets when it changed.
    static func publishProEntitlement(_ isPro: Bool, reload: Bool) {
        WidgetAppGroupStorage.setProEntitlement(isPro)
        guard reload else { return }
        for kind in [
            WidgetShared.signatureKind,
            WidgetShared.consistencyKind,
            WidgetShared.trainingLoadKind,
        ] {
            WidgetCenter.shared.reloadTimelines(ofKind: kind)
        }
    }

    static func mirrorPreferences(unit: WeightUnit) {
        WidgetAppGroupStorage.setWeightUnit(unit)
    }
}
