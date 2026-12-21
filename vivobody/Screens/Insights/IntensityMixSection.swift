//
//  IntensityMixSection.swift
//
//  Rep-range distribution as one bold instrument: twelve weeks of
//  completed, rep-tracked strength sets stacked across low (1–5),
//  moderate (6–12), and high (13+) ranges. The section's dominant zone
//  wears the accent across every week so orange keeps one meaning; the
//  other zones step down through gray, and the current partial week is
//  dimmed so a week in progress never reads as a drop in volume. The
//  set-weighted migration verdict summarizes the chart above the range breakdown.

import Charts
import SwiftUI
import VivoKit

struct IntensityMixSection: View {
    let mix: IntensityMix
    let weeks: [IntensityWeek]
    let migration: RepRangeMigrationReport

    private var hasWeeklyData: Bool {
        weeks.contains { $0.total > 0 }
    }

    /// The mix's dominant range leads when available; otherwise the range
    /// carrying the most sets across the 12-week trend window owns the accent.
    private var accentZone: IntensityZone? {
        if let recent = mix.dominant {
            return recent
        }
        let totals = Dictionary(
            uniqueKeysWithValues: IntensityZone.allCases.map { zone in
                (zone, weeks.reduce(0) { $0 + $1.count(zone) })
            }
        )
        guard totals.values.reduce(0, +) > 0 else { return nil }
        return IntensityZone.allCases.max {
            totals[$0, default: 0] < totals[$1, default: 0]
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.md) {
            if hasWeeklyData {
                Text(migrationStatus.uppercased())
                    .font(.title2.bold())
                    .tracking(-0.8)
                    .foregroundStyle(Ink.studio)
                Divider()
                chart
                Divider()
                Text("REP RANGES").panelLegend()
                ForEach(IntensityZone.allCases, id: \.self) { zone in
                    HStack(spacing: Space.md) {
                        Rectangle().fill(color(zone)).frame(width: 12, height: 12)
                        Text("\(zone.repRange) reps").font(.headline)
                        Spacer(minLength: 0)
                        Text(mix.share(zone), format: .percent.precision(.fractionLength(0)))
                            .font(.title2.monospaced().bold())
                            .foregroundStyle(zone == accentZone ? Tint.primaryText : Ink.studio)
                    }
                    .accessibilityElement(children: .combine)
                    Divider()
                }
            } else {
                DormantSlotsCanvas(
                    slotCount: IntensityMix.minimumClearSampleSets,
                    filledSlots: 0,
                    legend: "0 of \(IntensityMix.minimumClearSampleSets) rep-tracked sets",
                    accessibilityLabel: "Rep-range signal building. 0 of \(IntensityMix.minimumClearSampleSets) rep-tracked strength sets collected. Log completed strength sets with reps to draw the weekly mix."
                )
                .frame(height: InsightChartCanvas.hero)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var migrationStatus: String {
        if !migration.hasTrend {
            return "trend building"
        }
        return switch migration.verdict {
        case .towardStrength: "lower-rep shift"
        case .towardEndurance: "higher-rep shift"
        case .stable: "stable range"
        }
    }

    // MARK: - Weekly chart

    private var chart: some View {
        Chart(chartRows) { row in
            BarMark(
                x: .value("Week", row.weekStart, unit: .weekOfYear),
                y: .value("Sets", row.sets),
                width: .ratio(0.86)
            )
            .foregroundStyle(color(row.zone))
            .opacity(row.isPartial ? 0.55 : 1)
        }
        .chartXScale(range: .plotDimension(startPadding: 6, endPadding: 18))
        .chartXAxis { InsightChartAxis.dates() }
        .chartYAxis { InsightChartAxis.counts() }
        .frame(height: 218)
        .accessibilityLabel("Weekly rep-range mix: " + IntensityZone.allCases.map { "\($0.repRange) reps" }.joined(separator: ", "))
        .accessibilityValue(chartAccessibilitySummary)
    }

    private var chartRows: [WeekZoneSets] {
        weeks.flatMap { week in
            IntensityZone.allCases.map { zone in
                WeekZoneSets(
                    weekStart: week.weekStart,
                    zone: zone,
                    sets: week.count(zone),
                    isPartial: week.isCurrentWeek
                )
            }
        }
    }

    private var chartAccessibilitySummary: String {
        let activeWeeks = weeks.count(where: { $0.total > 0 })
        let sets = weeks.reduce(0) { $0 + $1.total }
        var summary = "\(sets) rep-tracked \(sets == 1 ? "set" : "sets") across \(activeWeeks) active \(activeWeeks == 1 ? "week" : "weeks")"
        if let dominant = accentZone {
            summary += ". Dominant range, \(dominant.label.lowercased()) (\(dominant.repRange) reps)"
        }
        return summary
    }

    // MARK: - Colors

    private func color(_ zone: IntensityZone) -> Color {
        if zone == accentZone {
            return Tint.primary
        }
        switch zone {
        case .strength: return Ink.secondary
        case .hypertrophy: return Ink.tertiary
        case .endurance: return Ink.quaternary
        }
    }
}

/// One zone's set count inside one calendar week of the trend window.
private struct WeekZoneSets: Identifiable {
    let weekStart: Date
    let zone: IntensityZone
    let sets: Int
    let isPartial: Bool

    var id: String {
        "\(weekStart.timeIntervalSince1970)-\(zone.repRange)"
    }
}
