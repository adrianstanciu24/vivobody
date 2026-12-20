//
//  PersonalRecordsScreen.swift
//  vivobody
//
//  The full PR wall, pushed from the Me tab. Every record-eligible
//  exercise's standing performance — load then reps, load then duration,
//  or duration alone according to its snapshotted semantics —
//  ordered by how recently it was set, so fresh achievements lead.
//  Records set in the last 30 days wear the accent.
//

import SwiftUI
import VivoKit

struct PersonalRecordsScreen: View {
    @Environment(\.sessionAnalytics) private var sessionAnalytics

    @AppStorage(SettingsKey.weightUnit)
    private var weightUnitRaw: String = SettingsDefaults.weightUnit

    private var weightUnit: WeightUnit {
        WeightUnit(rawValue: weightUnitRaw) ?? .lb
    }

    var body: some View {
        let records = sessionAnalytics?.standingRecords ?? []

        ScrollView {
            if sessionAnalytics?.hasCoreReports == false {
                VStack(spacing: Space.lg) {
                    InstrumentLoading(label: "Checking records")
                    PendingTrainingRows()
                }
                .padding(.top, Space.sm)
            } else if records.isEmpty {
                ContentUnavailableView(
                    "No records yet",
                    systemImage: "trophy",
                    description: Text("Log an exercise across two or more workouts and your best set lands here.")
                )
                .padding(.top, Space.section)
            } else {
                VStack(spacing: Space.sm) {
                    ForEach(records) { record in
                        PRRow(record: record, unit: weightUnit)
                    }
                }
                .padding(.top, Space.sm)
                .padding(.bottom, Space.section + Space.md)
            }
        }
        .contentMargins(.horizontal, Space.gutter, for: .scrollContent)
        .scrollBounceBehavior(.basedOnSize, axes: .vertical)
        .screenBackground()
        .navigationTitle("Personal Records")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// One PR-wall row: exercise name + group/date subtitle, standing
/// record on the right. Shared shape between the wall and the Me-tab
/// preview so a record reads identically in both places.
struct PRRow: View {
    let record: StandingRecord
    let unit: WeightUnit

    private var isRecent: Bool {
        record.date >= Calendar.current.date(byAdding: .day, value: -30, to: Date()) ?? .distantFuture
    }

    var body: some View {
        KitRow(
            title: record.name,
            subtitle: subtitle
        ) {
            // Record ordering uses effective load; presentation keeps
            // the raw number's meaning visible (BW + load / assistance).
            // Splitting the hierarchy (huge weight, small dim
            // qualifier) keeps the trailing value on ONE line — the
            // old single statValue string wrapped mid-value next to
            // long exercise names, centering "× 12" under the weight.
            HStack(alignment: .lastTextBaseline, spacing: Space.xs) {
                if isRecent {
                    Image(systemName: "sparkles")
                        .font(Typography.caption)
                        .foregroundStyle(Tint.primaryText)
                }
                Text(headlineValue)
                    .font(Typography.statValue)
                    .foregroundStyle(isRecent ? Tint.primaryText : Ink.primary)
                    .monospacedDigit()
                if let qualifier = qualifierValue {
                    Text(qualifier)
                        .font(Typography.metricInline)
                        .foregroundStyle(Ink.tertiary)
                        .monospacedDigit()
                }
            }
            .lineLimit(1)
            .fixedSize()
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(PRRow.recordValue(record, unit: unit))
        }
    }

    /// The big numeral: the record's weight, or the hold time when
    /// the exercise is an unloaded timed hold.
    private var headlineValue: String {
        let point = record.point
        switch point.trackingMode {
        case .reps:
            return point.loadMode.loggedLoadLabel(
                point.topWeight,
                unit: unit,
                includeUnit: false
            ) ?? "—"
        case .duration:
            if point.performanceSemanticKind.comparesLoad,
               let load = point.loadMode.loggedLoadLabel(
                   point.topWeight,
                   unit: unit,
                   includeUnit: false
               )
            {
                return load
            }
            return DurationFormatter.string(point.topDuration)
        }
    }

    /// The small dim qualifier ("× 12", "× 0:45"); nil when the
    /// headline already says everything (bare hold, no record).
    private var qualifierValue: String? {
        let point = record.point
        switch point.trackingMode {
        case .reps:
            return "× \(point.topReps)"
        case .duration:
            guard point.performanceSemanticKind.comparesLoad,
                  point.loadMode.loggedLoadLabel(
                      point.topWeight,
                      unit: unit,
                      includeUnit: false
                  ) != nil else { return nil }
            return "× \(DurationFormatter.string(point.topDuration))"
        }
    }

    private var subtitle: String {
        let parts = [record.group.displayName, RelativeDate.short(record.date)]
        return parts.joined(separator: " · ")
    }

    /// Mode-aware standing record: "145 × 8" for reps, "1:30" for a
    /// hold (or "25 × 0:45" when the hold is loaded).
    static func recordValue(_ record: StandingRecord, unit: WeightUnit) -> String {
        let point = record.point
        switch point.trackingMode {
        case .reps:
            let load = point.loadMode.loggedLoadLabel(
                point.topWeight,
                unit: unit,
                includeUnit: true
            )
            return load.map { "\($0) × \(point.topReps)" } ?? CountLabel.string(point.topReps, "rep")
        case .duration:
            let time = DurationFormatter.string(point.topDuration)
            guard point.performanceSemanticKind.comparesLoad,
                  let load = point.loadMode.loggedLoadLabel(
                      point.topWeight,
                      unit: unit,
                      includeUnit: true
                  ) else { return time }
            return "\(load) × \(time)"
        }
    }
}

#Preview {
    NavigationStack {
        PersonalRecordsScreen()
    }
    .preferredColorScheme(.dark)
}
