//
//  ConsistencySection.swift
//  vivobody
//
//  Training rhythm as one card led by cadence and the calendar, not prose.
//  Weekly cadence is the large readout; the contribution heatmap is the
//  dominant instrument with month and weekday anchors, and the weekly-sets
//  sparkline draws the six-month volume direction beneath it. Week streak,
//  days trained, and average reps in reserve remain compact supporting reads. Before any workout exists, a
//  dormant canvas holds the same geometry while the first four recent
//  workouts collect.
//

import Charts
import SwiftUI
import VivoKit

struct ConsistencySection: View {
    let report: ConsistencyReport
    let allTimeSessionsPerWeek: Double
    var lanes: DashboardLanes?
    @State private var selection: Date?
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private let settledRhythmWorkouts = 4

    var body: some View {
        VStack(alignment: .leading, spacing: Space.lg) {
            SectionHeader(
                title: "Consistency",
                trailing: trailingStatus,
                trailingIsInProgress: isBuilding,
                accessibilityIdentifier: "insightsRhythmInstrument"
            )
            .horizontallyPlaced(in: lanes?.leading)

            if !report.hasActivity {
                VStack(alignment: .leading, spacing: Space.lg) {
                    DormantSlotsCanvas(
                        slotCount: settledRhythmWorkouts,
                        filledSlots: report.recentSessions,
                        legend: "\(report.recentSessions) of \(settledRhythmWorkouts) recent workouts",
                        accessibilityLabel: "Consistency building. \(report.recentSessions) of \(settledRhythmWorkouts) recent workouts completed. Complete a workout to start your training calendar."
                    )
                    .frame(height: InsightChartCanvas.hero)

                    Text("Complete a workout to start your training calendar.")
                        .font(Typography.caption)
                        .foregroundStyle(Ink.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityHidden(true)
                }
                .horizontallyPlaced(in: lanes?.leading)
            } else {
                calendarCard
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Header status

    private var trailingStatus: String {
        if !report.hasActivity {
            return "waiting for first workout"
        }
        if report.recentSessions < settledRhythmWorkouts {
            return "\(report.recentSessions) of \(settledRhythmWorkouts) workouts"
        }
        return "last 6 months"
    }

    private var isBuilding: Bool {
        !report.hasActivity || report.recentSessions < settledRhythmWorkouts
    }

    // MARK: - Calendar card

    private var calendarCard: some View {
        InsightsColumns(lanes: lanes, spacing: Space.lg) {
            Text("Workouts / week").panelLegend()
            let cadenceLayout = dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: Space.lg))
                : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: Space.xl))
            cadenceLayout {
                MetricView(
                    label: "Last 4 weeks",
                    value: InsightsFormat.perWeekLabel(report.sessionsPerWeek),
                    valueFont: .system(size: 62, weight: .semibold, design: .rounded)
                )
                .accessibilityLabel("\(InsightsFormat.perWeekLabel(report.sessionsPerWeek)) workouts per week, last 4 weeks")
                .accessibilityIdentifier("insightsRecentCadence")
                MetricView(
                    label: "All time",
                    value: InsightsFormat.perWeekLabel(allTimeSessionsPerWeek),
                    valueFont: .system(size: 26, weight: .bold, design: .monospaced)
                )
                .accessibilityLabel("\(InsightsFormat.perWeekLabel(allTimeSessionsPerWeek)) workouts per week, all time")
                .accessibilityIdentifier("insightsLifetimeCadence")
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            ConsistencyHeatmap(
                weeks: report.weeks,
                daysTrained: report.daysTrainedInWindow,
                selection: selectedDay?.date,
                select: { selection = $0 }
            )
            .insightDetents(selection)
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)

            if let day = selectedDay {
                readingLayout {
                    Text(day.date.formatted(.dateTime.weekday().month().day()))
                    if !dynamicTypeSize.isAccessibilitySize {
                        Spacer()
                    }
                    Text(day.sets > 0 ? setLabel(day.sets) : "No sets")
                        .foregroundStyle(Tint.primaryText)
                }
                .font(Typography.headline)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("insightsCalendarReading")
            }
            heatmapLegend
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)

            Text("Each dot is one day. Larger, brighter dots mean more sets. Tap or drag across days to see counts.")
                .font(Typography.caption)
                .foregroundStyle(Ink.secondary)
                .fixedSize(horizontal: false, vertical: true)

        } trailing: {
            weeklyVolumeSpark

            Rectangle()
                .fill(Surface.edge)
                .frame(height: 0.5)

            StatStrip(
                stats: [
                    Stat(
                        value: "\(report.weekStreak)",
                        label: "Week streak"
                    ),
                    Stat(
                        value: "\(report.daysTrainedInWindow)",
                        label: "Days trained"
                    ),
                    Stat(
                        value: report.averageRIR.map(formatRIR) ?? "—",
                        label: "Avg reps in reserve"
                    ),
                ],
                edgeAligned: true
            )
            .padding(.vertical, Space.xs)
        }
    }

    private var selectedDay: ConsistencyDay? {
        let days = report.weeks.flatMap(\.self).filter(\.isInRange)
        return days.first { $0.date == selection } ?? days.last(where: { $0.sets > 0 }) ?? days.last
    }

    private var readingLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Space.xs))
            : AnyLayout(HStackLayout())
    }

    private func selectWeek(_ index: Int) {
        guard index >= 0, index < report.weeks.count - 1 else { return }
        let days = report.weeks[index].filter(\.isInRange)
        if let date = days.last(where: { $0.sets > 0 })?.date ?? days.last?.date, date != selectedDay?.date {
            selection = date
        }
    }

    // MARK: - Sets-per-week sparkline

    /// Completed set count per week across the same six-month window
    /// as the heatmap. The current partial week is omitted so a week
    /// in progress never looks like a sudden drop in training. The
    /// trailing token doubles as the compact RIR-coverage read.
    private var weeklyVolumeSpark: some View {
        let weekly = report.weeks.dropLast().enumerated().map { index, column in
            WeeklyVolumePoint(
                week: index,
                sets: column.filter(\.isInRange).reduce(0) { $0 + $1.sets }
            )
        }
        let date = selectedDay?.date
        let highlight = report.weeks.firstIndex { column in column.contains { $0.date == date } }
        let index = highlight.flatMap { weekly.indices.contains($0) ? $0 : nil } ?? weekly.indices.last
        return VStack(alignment: .leading, spacing: Space.sm) {
            ViewThatFits(in: .horizontal) {
                HStack {
                    Text("Weekly sets")
                        .panelLegend()
                    Spacer()
                    Text(rirCoverageToken)
                        .panelLegend()
                        .fixedSize(horizontal: true, vertical: false)
                }

                VStack(alignment: .leading, spacing: Space.xs) {
                    Text("Weekly sets")
                        .panelLegend()
                    Text(rirCoverageToken)
                        .panelLegend()
                }
            }
            Chart(weekly) { point in
                RectangleMark(
                    xStart: .value("Week start", Double(point.week) - 0.29),
                    xEnd: .value("Week end", Double(point.week) + 0.29),
                    yStart: .value("Baseline", 0),
                    yEnd: .value("Sets", point.sets)
                )
                .foregroundStyle(point.week == index ? Tint.primary : Ink.secondary)
                .accessibilityLabel("Week \(point.week + 1)")
                .accessibilityValue(setLabel(point.sets))
            }
            .chartXScale(domain: -0.5 ... max(0.5, Double(weekly.count) - 0.5))
            .chartXAxis(.hidden)
            .chartYAxis(.hidden)
            .frame(height: 130)
            .insightTrace()
            .overlay {
                GeometryReader { proxy in
                    TimelineTouch { point in
                        guard !weekly.isEmpty, proxy.size.width > 0 else { return }
                        selectWeek(min(weekly.count - 1, max(0, Int(point.x / proxy.size.width * CGFloat(weekly.count)))))
                    }
                    .accessibilityHidden(true)
                }
            }
            .accessibilityLabel(Text("Completed sets per week over the last six months"))
            .accessibilityValue(weeklySparkAccessibilityValue(weekly))
            if let index, let start = report.weeks[index].first(where: \.isInRange)?.date,
               let end = report.weeks[index].last(where: \.isInRange)?.date
            {
                readingLayout {
                    Text(start.formatted(.dateTime.month().day()) + " – " + end.formatted(.dateTime.month().day()))
                    if !dynamicTypeSize.isAccessibilitySize {
                        Spacer()
                    }
                    Text(setLabel(weekly[index].sets)).foregroundStyle(Tint.primaryText)
                }
                .font(Typography.headline)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("insightsWeeklyReading")
                .accessibilityActions {
                    if index > 0 {
                        Button("Previous week") { selectWeek(index - 1) }
                    }
                    if index < weekly.count - 1 {
                        Button("Next week") { selectWeek(index + 1) }
                    }
                }
            }
        }
    }

    private var rirCoverageToken: String {
        guard report.rirEligibleSets > 0 else { return "Effort not logged" }
        let percent = Int((report.rirCoverage * 100).rounded())
        return "Effort logged on \(percent)% of sets"
    }

    private func weeklySparkAccessibilityValue(
        _ weekly: [WeeklyVolumePoint]
    ) -> String {
        let active = weekly.count(where: { $0.sets > 0 })
        let latest = weekly.last?.sets ?? 0
        let peak = weekly.map(\.sets).max() ?? 0
        return "\(active) active \(active == 1 ? "week" : "weeks"). Last full week, \(setLabel(latest)). Peak week, \(setLabel(peak))."
    }

    private func setLabel(_ count: Int) -> String {
        "\(count) \(count == 1 ? "set" : "sets")"
    }

    private func formatRIR(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(1)))
    }

    // MARK: - Heatmap legend

    private var heatmapLegend: some View {
        HStack(spacing: Space.sm) {
            Text("Daily sets")
                .panelLegend()
            Spacer()
            Text("Less")
                .font(Typography.caption)
                .foregroundStyle(Ink.tertiary)
            ForEach(0 ... 4, id: \.self) { level in
                Circle()
                    .fill(heatmapFill(level: level))
                    .frame(width: CGFloat(4 + 2 * level), height: 12)
            }
            Text("More")
                .font(Typography.caption)
                .foregroundStyle(Ink.tertiary)
        }
    }
}

/// One point of the weekly-volume sparkline: total completed sets in a
/// given week of the heatmap window.
private struct WeeklyVolumePoint: Identifiable {
    var id: Int {
        week
    }

    let week: Int
    let sets: Int
}

/// Shade for a heatmap level — a faint card tint at rest ramping
/// to the full accent on a big day.
private func heatmapFill(level: Int) -> Color {
    switch level {
    case 1: Tint.primary.opacity(0.30)
    case 2: Tint.primary.opacity(0.55)
    case 3: Tint.primary.opacity(0.78)
    case 4: Tint.primary
    default: Ink.primary.opacity(0.21)
    }
}

// MARK: - Consistency heatmap

/// Six months of training days as a contribution grid: columns are
/// locale-aware weeks (oldest → newest), rows are weekdays. Month and
/// weekday anchors make the compressed calendar orientable; today wears
/// a ring, and future days in the current week sit faint.
private struct ConsistencyHeatmap: View {
    let weeks: [[ConsistencyDay]]
    let daysTrained: Int
    let selection: Date?
    let select: (Date) -> Void

    private let spacing: CGFloat = 3
    private let weekdayGutter: CGFloat = 14
    private let anchorGap: CGFloat = 4
    private var rowCount: Int {
        max(weeks.map(\.count).max() ?? 0, 1)
    }

    private var columnCount: Int {
        max(weeks.count, 1)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            monthAnchorRow

            Canvas { context, size in
                let step = (size.width + spacing) / CGFloat(columnCount)
                for (col, week) in weeks.enumerated() {
                    for (row, day) in week.enumerated() {
                        let x = (CGFloat(col) + 0.5) * step - spacing / 2
                        let y = CGFloat(row) * 19 + 6.5
                        let radius = min(step * 0.43, CGFloat(2 + day.level))
                        let rect = CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)
                        let color = heatmapFill(level: day.level).opacity(day.isInRange ? 1 : 0.22)
                        context.fill(Path(ellipseIn: rect), with: .color(color))
                        if day.date == selection || day.isToday {
                            let ring = CGRect(x: x - 6.5, y: y - 6.5, width: 13, height: 13)
                            context.stroke(Path(ellipseIn: ring), with: .color(day.date == selection ? Ink.studio : Ink.secondary), lineWidth: 1)
                        }
                    }
                }
            }
            .frame(height: CGFloat(rowCount) * 19 - 6)
            .insightTrace()
            .overlay {
                GeometryReader { geometry in
                    TimelineTouch { point in
                        let step = (geometry.size.width + spacing) / CGFloat(columnCount)
                        let col = min(columnCount - 1, max(0, Int((point.x + spacing / 2) / step)))
                        let row = min(rowCount - 1, max(0, Int((point.y + 3) / 19)))
                        guard weeks.indices.contains(col), weeks[col].indices.contains(row) else { return }
                        let day = weeks[col][row]
                        if day.isInRange, day.date != selection {
                            select(day.date)
                        }
                    }
                }
            }
            .padding(.leading, weekdayGutter + anchorGap)
            .overlay(alignment: .topLeading) {
                weekdayAnchorOverlay
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Training calendar")
        .accessibilityValue(accessibilitySummary)
        .accessibilityIdentifier("insightsCalendar")
        .accessibilityAction(named: "Previous day") { shift(-1) }
        .accessibilityAction(named: "Next day") { shift(1) }
    }

    private func shift(_ offset: Int) {
        let days = weeks.flatMap(\.self).filter(\.isInRange)
        let current = days.firstIndex { $0.date == selection } ?? days.lastIndex { $0.sets > 0 } ?? days.count - 1
        let target = current + offset
        if days.indices.contains(target) {
            select(days[target].date)
        }
    }

    private var monthAnchorRow: some View {
        GeometryReader { proxy in
            let usableWidth = max(0, proxy.size.width - weekdayGutter - anchorGap)
            let step = (usableWidth + spacing) / CGFloat(columnCount)

            ZStack(alignment: .topLeading) {
                ForEach(monthAnchors) { anchor in
                    Text(anchor.label)
                        .font(Typography.metricMicro)
                        .foregroundStyle(Ink.tertiary)
                        .lineLimit(1)
                        .offset(
                            x: weekdayGutter + anchorGap
                                + min(
                                    CGFloat(anchor.weekIndex) * step,
                                    max(0, usableWidth - 24)
                                )
                        )
                }
            }
        }
        .frame(height: 12)
        .accessibilityHidden(true)
    }

    private var weekdayAnchorOverlay: some View {
        GeometryReader { _ in
            ForEach(0 ..< rowCount, id: \.self) { index in
                Text(weekdayLabel(at: index))
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundStyle(Ink.tertiary)
                    .frame(width: weekdayGutter, height: 13)
                    .offset(y: CGFloat(index) * 19)
            }
        }
        .accessibilityHidden(true)
    }

    private var monthAnchors: [HeatmapMonthAnchor] {
        var anchors: [HeatmapMonthAnchor] = []
        var previousMonth: Int?
        let calendar = Calendar.current

        for (index, week) in weeks.enumerated() {
            guard let date = week.first?.date else { continue }
            let month = calendar.component(.month, from: date)
            if previousMonth != month {
                anchors.append(HeatmapMonthAnchor(
                    weekIndex: index,
                    label: date.formatted(.dateTime.month(.abbreviated))
                ))
                previousMonth = month
            }
        }
        // A six-month grid can begin during the last few days of a month.
        // Suppress that partial-month label when the next anchor would sit
        // beside it; all complete months remain visible and legible.
        if anchors.count > 1,
           anchors[1].weekIndex - anchors[0].weekIndex < 3
        {
            anchors.removeFirst()
        }
        return anchors
    }

    private func weekdayLabel(at index: Int) -> String {
        guard let date = weeks.first?.element(at: index)?.date else { return "" }
        return date.formatted(.dateTime.weekday(.narrow))
    }

    private var accessibilitySummary: String {
        let activeWeeks = weeks.count(where: { week in
            week.contains { $0.isInRange && $0.sets > 0 }
        })
        let recentDays = weeks.suffix(4)
            .flatMap(\.self)
            .count(where: { $0.isInRange && $0.sets > 0 })

        let latest = weeks.flatMap(\.self)
            .filter { $0.isInRange && $0.sets > 0 }
            .max { $0.date < $1.date }

        var parts = [
            "\(daysTrained) trained \(daysTrained == 1 ? "day" : "days") across \(activeWeeks) active \(activeWeeks == 1 ? "week" : "weeks") in the last 6 months",
            "\(recentDays) trained \(recentDays == 1 ? "day" : "days") in the last 4 weeks",
        ]
        if let latest {
            parts.append(
                "Most recent, \(latest.date.formatted(date: .long, time: .omitted)), \(latest.sets) \(latest.sets == 1 ? "set" : "sets")"
            )
        }
        if let day = weeks.joined().first(where: { $0.date == selection }) {
            parts.append("Selected \(day.date.formatted(date: .long, time: .omitted)), \(CountLabel.string(day.sets, "set"))")
        }
        return parts.joined(separator: ". ") + "."
    }
}

private struct HeatmapMonthAnchor: Identifiable {
    var id: Int {
        weekIndex
    }

    let weekIndex: Int
    let label: String
}

private extension Collection {
    func element(at offset: Int) -> Element? {
        guard offset >= 0 else { return nil }
        let index = self.index(startIndex, offsetBy: offset, limitedBy: endIndex)
        guard let index, index != endIndex else { return nil }
        return self[index]
    }
}
