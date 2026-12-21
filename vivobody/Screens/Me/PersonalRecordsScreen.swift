//
//  PersonalRecordsScreen.swift
//  vivobody
//
//  Standing records from Insights and Me are ordered by most recent achievement.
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

        let loading = sessionAnalytics?.hasCoreReports == false
        ReportPrintScroll { topInset in
            LazyVStack(alignment: .leading, spacing: 0) {
                ReportPrintHeader(
                    topInset: topInset,
                    title: "Personal Records",
                    countLabel: loading ? nil : CountLabel.string(records.count, "record"),
                    headingID: "personalRecordsHeading"
                )
                if loading {
                    VStack(spacing: Space.lg) {
                        InstrumentLoading(label: "Checking records")
                        PendingTrainingRows()
                    }
                    .padding(Space.gutter)
                } else if records.isEmpty {
                    VStack(alignment: .leading, spacing: Space.sm) {
                        Text("No records yet").font(.title2.bold())
                        Text("Log an exercise across two or more workouts and your best set lands here.")
                            .foregroundStyle(Ink.secondary)
                    }
                    .padding(Space.gutter)
                } else {
                    ForEach(records) { record in
                        PRRow(record: record, unit: weightUnit)
                            .padding(.horizontal, Space.gutter)
                    }
                }
            }
            .padding(.bottom, Space.section + Space.md)
        }
    }
}

struct PRRow: View {
    let record: StandingRecord
    let unit: WeightUnit

    private var isRecent: Bool {
        record.date >= Calendar.current.date(byAdding: .day, value: -30, to: Date()) ?? .distantFuture
    }

    var body: some View {
        let value = Self.recordValue(record, unit: unit)
        VStack(alignment: .leading, spacing: Space.sm) {
            Text(record.name)
                .font(.title3.bold())
                .tracking(-0.6)
                .foregroundStyle(Ink.studio)
                .fixedSize(horizontal: false, vertical: true)
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: Space.sm) {
                    metadata.fixedSize()
                    Spacer(minLength: 0)
                    performance(value).fixedSize()
                }
                VStack(alignment: .leading, spacing: Space.xs) {
                    metadata
                    performance(value)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, Space.lg)
        .overlay(alignment: .bottom) { Divider() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(record.name), \(subtitle), \(value)")
    }

    private var metadata: some View {
        Text(subtitle.uppercased())
            .font(.caption.monospaced())
            .foregroundStyle(Ink.secondary)
    }

    private func performance(_ value: String) -> some View {
        Text(value)
            .font(.title3.monospaced().bold())
            .foregroundStyle(isRecent ? Tint.primaryText : Ink.studio)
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
