//
//  InsightsStrength.swift
//  vivobody
//
//  Estimated strength and actual standing performances have different
//  eligibility rules. Keep both tied to their original archive series.
//

import SwiftUI
import VivoKit

struct InsightsStrength: View {
    let core: SessionAnalytics.CoreReports
    @Environment(\.dynamicTypeSize) private var typeSize

    @AppStorage(SettingsKey.weightUnit) private var unitRaw: String = SettingsDefaults.weightUnit
    private var unit: WeightUnit {
        WeightUnit(rawValue: unitRaw) ?? .lb
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.sm) {
            SectionHeader(title: "Strength", trailing: "Est. 1RM · \(unit.symbol)")
            if core.strength.stats.isEmpty {
                Text("Strength trends need four comparable workouts spanning at least two weeks.")
                    .font(Typography.caption).foregroundStyle(Ink.secondary)
            } else {
                ForEach(core.strength.stats.prefix(3)) { stat in
                    if let progress = core.progress.first(where: { $0.id == stat.id }) {
                        lift(stat, progress: progress)
                        Divider()
                    }
                }
            }
        }
        NavigationLink {
            PersonalRecordsScreen()
        } label: {
            VStack(alignment: .leading, spacing: Space.sm) {
                SectionHeader(title: "Personal records", trailing: "All time", showsDisclosure: true)
                if core.standingRecords.isEmpty {
                    Text("Repeat an exercise in another workout to establish a record.")
                        .font(Typography.caption).foregroundStyle(Ink.secondary)
                } else {
                    ForEach(core.standingRecords.prefix(3)) { record in
                        ViewThatFits(in: .horizontal) {
                            HStack {
                                Text(record.name).fixedSize()
                                Spacer()
                                recordValue(record).fixedSize()
                            }
                            VStack(alignment: .leading) {
                                Text(record.name)
                                recordValue(record)
                            }
                        }
                        .frame(minHeight: Space.tapMin)
                        Divider()
                    }
                }
            }
            .contentShape(Rectangle())
            .multilineTextAlignment(.leading)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("insightsRecordsLink")
    }

    private func recordValue(_ record: StandingRecord) -> some View {
        Text(PRRow.recordValue(record, unit: unit))
            .font(.system(.subheadline, design: .monospaced))
            .foregroundStyle(Ink.secondary)
    }

    private func lift(_ stat: StrengthOutlookStat, progress: ExerciseProgress) -> some View {
        let now = Date.now
        let points = progress.points.lazy.filter { $0.estimated1RM > 0 && $0.date <= now }
        let recent = Array(points.suffix(12))
        let value = WeightFormatter.string(stat.currentE1RM, unit: unit)
        return NavigationLink {
            InsightsPrintReport(
                title: stat.exercise, scope: "All time",
                summary: "Strength", headingID: "insightsStrengthHeading", wrapsTitle: true
            ) {
                ExerciseStrengthTrendCard(exerciseName: stat.exercise, stat: stat, readinessDates: [],
                                          visiblePoints: Array(points), rangeLabel: "All time", unit: unit, printed: true)
                    .accessibilityIdentifier("insightsStrengthDetail")
            }
        } label: {
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout(spacing: Space.md))
            layout {
                Text(stat.exercise).multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                spark(recent.map(\.estimated1RM))
                    .frame(width: 82, height: 34)
                Text(value).font(Typography.metricInline).monospacedDigit()
            }
            .frame(minHeight: Space.tapMin)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(stat.exercise), estimated one-rep max \(value)")
        .accessibilityIdentifier("insightsStrengthTrend")
    }

    private func spark(_ readings: [Double]) -> some View {
        Canvas { context, size in
            guard let low = readings.min(), let high = readings.max(), readings.count > 1 else { return }
            var line = Path()
            for (i, value) in readings.enumerated() {
                let fraction = high == low ? 0.5 : (value - low) / (high - low)
                let p = CGPoint(x: (size.width - 6) * CGFloat(i) / CGFloat(readings.count - 1),
                                y: 4 + (size.height - 8) * (1 - fraction))
                if i == 0 {
                    line.move(to: p)
                } else {
                    line.addLine(to: p)
                }
            }
            context.stroke(line, with: .color(Ink.secondary), lineWidth: 1.2)
            if let end = line.currentPoint {
                context.fill(Path(ellipseIn: CGRect(x: end.x - 3, y: end.y - 3, width: 6, height: 6)), with: .color(Tint.primary))
            }
        }
    }
}
