//
//  TrainingLoadSection.swift
//  vivobody
//
//  The personal workload lens as one bold instrument: the rolling
//  seven-day line in orange against the user's own recent-range band,
//  with the current seven-day value and Below / Within / Above verdict
//  promoted to a large readout above the chart. A slim driver strip sits
//  under the chart inside the same card. Before any qualifying work is
//  logged, a dormant canvas fills the same geometry — baseline weeks as
//  slots, baseline days as a span track — so the empty state is the
//  chart not yet drawn, never a text card.
//

import Charts
import SwiftUI
import VivoKit

struct TrainingLoadSection: View {
    let report: TrainingLoadReport
    @State private var selectedDate: Date?
    @Environment(\.dynamicTypeSize) private var typeSize

    private var reading: LoadPoint? {
        report.points.first { $0.date == selectedDate } ?? report.points.last
    }

    @AppStorage(SettingsKey.weightUnit)
    private var unitRaw: String = SettingsDefaults.weightUnit

    private var unit: WeightUnit {
        WeightUnit(rawValue: unitRaw) ?? .lb
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.lg) {
            SectionHeader(
                title: "Training load",
                trailing: report.points.isEmpty ? "waiting for sets" : "last 12 weeks",
                trailingIsInProgress: report.points.isEmpty,
                accessibilityIdentifier: "insightsLoadInstrument"
            )

            if report.points.isEmpty {
                VStack(alignment: .leading, spacing: Space.lg) {
                    DormantSlotsCanvas(
                        slotCount: TrainingLoadReport.requiredActiveBaselineWeeks,
                        filledSlots: report.activeBaselineWeeks,
                        legend: baselineLegend,
                        spanFraction: baselineDayFraction,
                        accessibilityLabel: baselineAccessibilityLabel
                    )
                    .frame(height: InsightChartCanvas.hero)

                    Text(baselineCaption)
                        .font(Typography.caption)
                        .foregroundStyle(Ink.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityHidden(true)
                }
            } else {
                VStack(alignment: .leading, spacing: Space.lg) {
                    if let reading {
                        let date = reading.date.formatted(date: .abbreviated, time: .omitted)
                        loadReadout
                            .accessibilityLabel("\(currentMetricLabel), \(verdictTitle). 7 days through \(date). \(readingCaption(reading))")
                            .accessibilityIdentifier("insightsLoadReading")
                            .accessibilityActions {
                                if let index = report.points.firstIndex(where: { $0.date == reading.date }) {
                                    if index > 0 {
                                        Button("Previous day") { selectedDate = report.points[index - 1].date }
                                    }
                                    if index < report.points.count - 1 {
                                        Button("Next day") { selectedDate = report.points[index + 1].date }
                                        Button("Latest load") { selectedDate = nil }
                                    }
                                }
                            }
                        VStack(alignment: .leading, spacing: Space.md) {
                            chart
                            InsightChartLegend(items: legendItems)
                            if selectedDate == reading.date {
                                VStack(alignment: .leading, spacing: Space.xs) {
                                    Text("7 days through \(date)")
                                        .font(Typography.headline)
                                    if let range = personalRange(reading) {
                                        Text("Personal range: \(range)")
                                            .font(Typography.caption)
                                            .foregroundStyle(Ink.secondary)
                                    }
                                }
                                .accessibilityHidden(true)
                            }
                        }
                    }

                    SectionHeader(title: "Last 7 days")
                        .padding(.top, InsightsSpacing.chart - Space.lg)
                    if let loadCoverageNote {
                        Text(loadCoverageNote)
                            .font(Typography.caption)
                            .foregroundStyle(Ink.tertiary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Rectangle()
                        .fill(Surface.edge)
                        .frame(height: 0.5)

                    driverStrip
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Current read

    private var loadReadout: some View {
        // Switching layouts based on the current number moves the plot
        // out from under a finger as it crosses the first baseline.
        let stacked = typeSize >= .xLarge || report.measure == .hardSets
        let layout = stacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Space.lg))
            : AnyLayout(HStackLayout(alignment: .bottom, spacing: Space.sm))
        return layout {
            currentMetric
                .frame(maxWidth: .infinity, alignment: .leading)
            verdictReadout
                .frame(maxWidth: .infinity, alignment: stacked ? .leading : .trailing)
        }
        .lineLimit(stacked ? nil : 1)
        .minimumScaleFactor(0.70)
        .accessibilityElement(children: .combine)
    }

    private var currentMetric: some View {
        MetricView(
            label: currentMetricLabel,
            value: currentMetricValue,
            unit: currentMetricUnit,
            valueFont: .system(size: 58, weight: .semibold, design: .rounded)
        )
    }

    private var currentMetricLabel: String {
        switch report.measure {
        case .volumeLoad: "Volume load · 7 days"
        case .hardSets: "Estimated hard sets · 7 days"
        }
    }

    private var currentMetricValue: String {
        formatMeasure(reading?.load ?? report.currentLoad)
    }

    private var currentMetricUnit: String? {
        report.measure == .volumeLoad ? unit.symbol : nil
    }

    private var verdictReadout: some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            Text(verdictTitle)
                .font(Typography.headline)
            Text(reading?.rangeLower != nil ? "vs personal range" : "personal range forming")
                .panelLegend()
        }
    }

    private var verdictTitle: String {
        guard let reading, let low = reading.rangeLower, let high = reading.rangeUpper else { return "Baseline building" }
        if reading.load < low {
            return "Below range"
        }
        return reading.load > high ? "Above range" : "Within range"
    }

    private func readingCaption(_ point: LoadPoint) -> String {
        let amount = spokenMeasure(point.load)
        guard let range = personalRange(point) else {
            return "\(amount). A personal range needs \(TrainingLoadReport.baselineMinimumDays) days and \(TrainingLoadReport.requiredActiveBaselineWeeks) active weeks."
        }
        return "\(amount). Personal range: \(range), based on the four preceding weeks."
    }

    private func personalRange(_ point: LoadPoint) -> String? {
        guard let low = point.rangeLower, let high = point.rangeUpper else { return nil }
        return "\(formatMeasure(low))–\(formatMeasure(high)) \(currentMetricUnit ?? "hard sets")"
    }

    // MARK: - Baseline (dormant) state

    private var baselineDayFraction: Double {
        min(
            1,
            max(
                0,
                Double(report.observedBaselineDays)
                    / Double(TrainingLoadReport.baselineMinimumDays)
            )
        )
    }

    private var baselineLegend: String {
        let days = min(report.observedBaselineDays, TrainingLoadReport.baselineMinimumDays)
        let weeks = min(report.activeBaselineWeeks, TrainingLoadReport.requiredActiveBaselineWeeks)
        return "\(days) of \(TrainingLoadReport.baselineMinimumDays) days logged · \(weeks) of \(TrainingLoadReport.requiredActiveBaselineWeeks) active weeks"
    }

    private var baselineAccessibilityLabel: String {
        let days = min(report.observedBaselineDays, TrainingLoadReport.baselineMinimumDays)
        let weeks = min(report.activeBaselineWeeks, TrainingLoadReport.requiredActiveBaselineWeeks)
        return "Training load building. \(days) of \(TrainingLoadReport.baselineMinimumDays) days and \(weeks) of \(TrainingLoadReport.requiredActiveBaselineWeeks) active weeks collected. \(baselineCaption)"
    }

    private var baselineCaption: String {
        "Complete working sets to start your 7-day load line. Your personal range forms after \(TrainingLoadReport.baselineMinimumDays) days and \(TrainingLoadReport.requiredActiveBaselineWeeks) active weeks."
    }

    // MARK: - Trend chart

    private var legendItems: [InsightChartLegend.Item] {
        var items = [InsightChartLegend.Item(label: "7-day load", color: Tint.primary)]
        if report.points.contains(where: { $0.rangeLower != nil }) {
            items.append(
                InsightChartLegend.Item(label: "Recent range", color: Ink.secondary)
            )
        }
        return items
    }

    private var chart: some View {
        Chart {
            ForEach(report.points) { point in
                if let lower = point.rangeLower,
                   let upper = point.rangeUpper
                {
                    AreaMark(
                        x: .value("Date", point.date),
                        yStart: .value("Range lower", chartValue(lower)),
                        yEnd: .value("Range upper", chartValue(upper))
                    )
                    .foregroundStyle(Ink.studio.opacity(0.14))
                }

                BarMark(x: .value("Date", point.date), y: .value(chartValueLabel, chartValue(point.load)), width: 1)
                    .foregroundStyle(Tint.primary.opacity(0.38))
                    .accessibilityHidden(true)

                LineMark(
                    x: .value("Date", point.date),
                    y: .value(chartValueLabel, chartValue(point.load))
                )
                .foregroundStyle(Tint.primary)
                .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
            }

            if let latest = reading {
                RuleMark(x: .value("Selected date", latest.date))
                    .foregroundStyle(Ink.studio.opacity(0.6))
                    .accessibilityHidden(true)
                PointMark(
                    x: .value("Selected date", latest.date),
                    y: .value("Selected \(chartValueLabel)", chartValue(latest.load))
                )
                .foregroundStyle(Ink.studio)
                .symbolSize(46)
            }
        }
        .chartXAxis {
            InsightChartAxis.dates(
                desiredCount: usesDetailedChartDates ? 4 : 3,
                density: usesDetailedChartDates ? .monthDay : .monthOnly
            )
        }
        .chartXScale(range: .plotDimension(startPadding: 6, endPadding: 18))
        .chartYAxis { InsightChartAxis.values(format: formatChartValue) }
        .chartOverlay { proxy in
            GeometryReader { geometry in
                if let frame = proxy.plotFrame {
                    let rect = geometry[frame]
                    TimelineTouch { point in
                        guard let date: Date = proxy.value(atX: max(0, min(rect.width, point.x - rect.minX))) else { return }
                        let nearest = report.points.min {
                            abs($0.date.timeIntervalSince(date)) < abs($1.date.timeIntervalSince(date))
                        }?.date
                        if nearest != reading?.date {
                            selectedDate = nearest
                        }
                    }
                    .accessibilityHidden(true)
                }
            }
        }
        .frame(height: InsightChartCanvas.hero)
        // Swift Charts centers the outermost tick labels on the plot edge.
        .padding(.vertical, Space.md)
        .insightTrace()
        .padding(.vertical, -Space.md)
        .insightDetents(selectedDate)
        // Keep Swift Charts' per-point accessibility representation so
        // VoiceOver users can inspect the trend instead of receiving a
        // single flattened summary.
        .accessibilityLabel("Training load trend")
        .accessibilityValue(chartAccessibilitySummary)
    }

    private var chartAccessibilitySummary: String {
        guard let latest = report.points.last else {
            return "No training load data"
        }
        let date = latest.date.formatted(date: .abbreviated, time: .omitted)
        let count = report.points.count
        return "\(count) daily \(count == 1 ? "value" : "values"). Latest, \(spokenMeasure(latest.load)) on \(date)."
    }

    private var usesDetailedChartDates: Bool {
        guard let first = report.points.first?.date,
              let last = report.points.last?.date else { return true }
        let days = Calendar.current.dateComponents([.day], from: first, to: last).day ?? 0
        return days < 45
    }

    // MARK: - Formatting and color

    private func format(_ value: Double) -> String {
        let digits = abs(value.rounded() - value) < 0.05 ? 0 : 1
        return value.formatted(.number.precision(.fractionLength(digits)))
    }

    private func formatMeasure(_ value: Double) -> String {
        switch report.measure {
        case .volumeLoad: WeightFormatter.volumeValue(value, unit: unit)
        case .hardSets: format(value)
        }
    }

    private func chartValue(_ value: Double) -> Double {
        report.measure == .volumeLoad
            ? WeightFormatter.toDisplay(value, unit: unit)
            : value
    }

    private func formatChartValue(_ value: Double) -> String {
        switch report.measure {
        case .volumeLoad:
            WeightFormatter.volumeString(
                WeightFormatter.toCanonical(value, unit: unit),
                unit: unit
            )
        case .hardSets:
            format(value)
        }
    }

    private func spokenMeasure(_ value: Double) -> String {
        switch report.measure {
        case .volumeLoad:
            "\(WeightFormatter.fullVolumeValue(value, unit: unit)) \(unit.displayName.lowercased()) of volume load"
        case .hardSets:
            "\(format(value)) estimated hard sets"
        }
    }

    private var chartValueLabel: String {
        switch report.measure {
        case .volumeLoad: "Volume load in \(unit.displayName.lowercased())"
        case .hardSets: "Estimated hard sets"
        }
    }

    @ViewBuilder
    private var driverStrip: some View {
        let sessions = Stat(
            value: "\(Int(report.drivers.sessions.current.rounded()))",
            label: "Workouts"
        )
        let heavySets = Stat(
            value: "\(Int(report.drivers.heavySets.current.rounded()))",
            label: "1–5 reps"
        )
        let moderateSets = Stat(
            value: "\(Int(report.drivers.moderateSets.current.rounded()))",
            label: "6–12 reps"
        )

        if report.measure == .volumeLoad {
            VStack(spacing: Space.md) {
                StatStrip(stats: [
                    Stat(
                        value: format(report.drivers.hardSets.current),
                        label: "Hard sets"
                    ),
                    sessions,
                ])
                Rectangle()
                    .fill(Surface.edge)
                    .frame(height: 0.5)
                StatStrip(stats: [heavySets, moderateSets])
            }
        } else {
            StatStrip(stats: [sessions, heavySets, moderateSets])
        }
    }

    private var loadCoverageNote: String? {
        guard report.measure == .volumeLoad else { return nil }
        switch report.loadAvailability {
        case .complete: return nil
        case .partial:
            return "Some sets have no comparable load, so this reading includes only known load."
        case .unavailable:
            return "Current sets have no comparable load, so this week's known subtotal is \(WeightFormatter.volumeString(0, unit: unit))."
        }
    }
}
