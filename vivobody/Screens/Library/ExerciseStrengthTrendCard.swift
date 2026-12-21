//
//  ExerciseStrengthTrendCard.swift
//  vivobody
//
//  The per-exercise estimated-strength instrument used by Exercise
//  Detail's e1RM progress mode. Before four comparable workouts span
//  two weeks it renders a dormant readiness instrument: qualifying
//  workouts fill slots on a flat baseline while a hairline track fills
//  toward the required day span — never a fake curve. Once qualified,
//  it presents the cached StrengthOutlook verdict and the selected
//  range of rep-adjusted e1RM history.
//

import Charts
import SwiftUI
import VivoKit

struct ExerciseStrengthTrendCard: View {
    let exerciseName: String
    let stat: StrengthOutlookStat?
    let readinessDates: [Date]
    let visiblePoints: [ExerciseProgressPoint]
    let rangeLabel: String
    let unit: WeightUnit
    var printed = false

    var body: some View {
        if let stat {
            populatedCard(stat)
        } else {
            buildingCard
        }
    }

    // MARK: - Building state

    private var buildingCard: some View {
        let state = buildingState

        return VStack(alignment: .leading, spacing: Space.lg) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: Space.md) {
                    Text("Trend building")
                        .panelLegendType()
                        .foregroundStyle(Tint.primaryText)
                    Spacer(minLength: Space.sm)
                    Text(state.progressLabel)
                        .font(Typography.metricMicro)
                        .foregroundStyle(Ink.secondary)
                        .monospacedDigit()
                }

                VStack(alignment: .leading, spacing: Space.xs) {
                    Text("Trend building")
                        .panelLegendType()
                        .foregroundStyle(Tint.primaryText)
                    Text(state.progressLabel)
                        .font(Typography.metricMicro)
                        .foregroundStyle(Ink.secondary)
                        .monospacedDigit()
                }
            }

            DormantTrendSlots(
                filledSlots: state.workouts,
                slotCount: StrengthOutlookBoard.minPoints,
                spanFraction: Double(state.spanDays)
                    / Double(StrengthOutlookBoard.minimumSpanDays)
            )
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(state.accessibilityLabel(exerciseName: exerciseName))
    }

    private var buildingState: ExerciseStrengthBuildingState {
        let calendar = Calendar.current
        let window = readinessDates
        let latest = window.last
        let first = window.first ?? latest
        let span: Int = if let first, let latest {
            max(
                0,
                calendar.dateComponents(
                    [.day],
                    from: calendar.startOfDay(for: first),
                    to: calendar.startOfDay(for: latest)
                ).day ?? 0
            )
        } else {
            0
        }
        return ExerciseStrengthBuildingState(
            workouts: min(window.count, StrengthOutlookBoard.minPoints),
            spanDays: min(span, StrengthOutlookBoard.minimumSpanDays)
        )
    }

    // MARK: - Qualified trend

    private func populatedCard(_ stat: StrengthOutlookStat) -> some View {
        let points = visiblePoints
        let delta = chartDelta(points)
        let color = trendColor(stat.trend)
        let textColor = trendTextColor(stat.trend)

        return VStack(alignment: .leading, spacing: printed ? Space.md : Space.lg) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: Space.md) {
                    Text("Estimated 1-rep max · \(confidenceTitle(stat.confidence))")
                        .panelLegendType()
                        .foregroundStyle(textColor)
                    Spacer(minLength: Space.sm)
                    Text("LAST \(stat.sampleCount) WORKOUTS · \(stat.spanDays) DAYS")
                        .font(Typography.metricMicro)
                        .foregroundStyle(Ink.secondary)
                        .monospacedDigit()
                }

                VStack(alignment: .leading, spacing: Space.xs) {
                    Text("Estimated 1-rep max · \(confidenceTitle(stat.confidence))")
                        .panelLegendType()
                        .foregroundStyle(textColor)
                    Text("LAST \(stat.sampleCount) WORKOUTS · \(stat.spanDays) DAYS")
                        .font(Typography.metricMicro)
                        .foregroundStyle(Ink.secondary)
                        .monospacedDigit()
                }
            }

            Text(printed ? trendHeadline(stat.trend).uppercased() : trendHeadline(stat.trend))
                .font(Typography.display)
                .tracking(printed ? -1.2 : 0)
                .foregroundStyle(Ink.primary)
                .fixedSize(horizontal: false, vertical: true)

            ViewThatFits(in: .horizontal) {
                HStack(alignment: .lastTextBaseline, spacing: Space.md) {
                    currentValue(stat)
                    Spacer(minLength: Space.sm)
                    if let delta {
                        rangeChange(delta, alignment: .trailing)
                    }
                }

                VStack(alignment: .leading, spacing: Space.sm) {
                    currentValue(stat)
                    if let delta {
                        rangeChange(delta, alignment: .leading)
                    }
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(summaryAccessibilityLabel(stat: stat, delta: delta))

            if !printed {
                trendRead(stat)
                    .padding(Space.md)
                    .contentChip(tint: color.opacity(0.10))
            }

            if points.count >= 2 {
                strengthChart(points: points, stat: stat, color: color)
            } else {
                rangePlaceholder
            }
            if printed {
                Divider()
                trendRead(stat)
            }
        }
    }

    private func currentValue(_ stat: StrengthOutlookStat) -> some View {
        HStack(alignment: .lastTextBaseline, spacing: 4) {
            Text(WeightFormatter.string(stat.currentE1RM, unit: unit, includeUnit: false))
                .font(printed ? .system(.largeTitle, design: .monospaced).bold() : Typography.statValue)
                .foregroundStyle(Ink.primary)
                .monospacedDigit()
            Text(unit.symbol)
                .font(Typography.metricUnit)
                .foregroundStyle(Ink.tertiary)
        }
    }

    private func rangeChange(
        _ delta: Double,
        alignment: HorizontalAlignment
    ) -> some View {
        VStack(alignment: alignment, spacing: 2) {
            Text(WeightFormatter.deltaString(delta, unit: unit))
                .font(Typography.metricInline)
                .foregroundStyle(
                    delta > 0
                        ? Tint.primaryText
                        : (delta < 0 ? Tint.danger : Ink.secondary)
                )
                .monospacedDigit()
            Text("\(rangeLabel.uppercased()) NET CHANGE")
                .panelLegend()
        }
    }

    private func trendRead(_ stat: StrengthOutlookStat) -> some View {
        VStack(alignment: .leading, spacing: Space.md) {
            HStack(alignment: .top, spacing: Space.md) {
                Image(systemName: trendSymbol(stat.trend))
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(trendTextColor(stat.trend))
                    .frame(width: 28, height: 28)
                    .accessibilityHidden(true)

                Text(trendDetail(stat))
                    .font(Typography.caption)
                    .foregroundStyle(Ink.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Text(estimateRecencyLabel(stat.daysSinceLastEstimate))
                .panelLegend()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            "\(trendTitle(stat.trend)). \(trendDetail(stat)) \(estimateRecencyLabel(stat.daysSinceLastEstimate))."
        )
    }

    private func strengthChart(
        points: [ExerciseProgressPoint],
        stat: StrengthOutlookStat,
        color: Color
    ) -> some View {
        let best = WeightFormatter.toDisplay(stat.bestE1RM, unit: unit)
        let current = WeightFormatter.toDisplay(stat.currentE1RM, unit: unit)
        let showsBestRule = abs(current - best) > 1e-6
        let domain = yDomain(
            points: points,
            additionalValue: showsBestRule ? best : nil
        )

        return Chart {
            bestEstimateRule(best: best, stat: stat, isShown: showsBestRule)
            trendLineMarks(points: points, color: color)
            latestEstimateMarks(points: points, color: color)
        }
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 3)) { _ in
                AxisGridLine().foregroundStyle(Surface.edge)
                AxisValueLabel(format: .dateTime.month(.abbreviated).day())
                    .font(Typography.metricMicro)
                    .foregroundStyle(Ink.tertiary)
            }
        }
        .chartXScale(
            range: .plotDimension(
                startPadding: Space.sm,
                endPadding: Space.xl
            )
        )
        .chartYScale(domain: domain)
        .chartYAxis { strengthYAxisMarks }
        .frame(height: printed ? 218 : 190)
        .accessibilityLabel("\(exerciseName) estimated one-rep max over \(rangeLabel.lowercased())")
        .accessibilityValue(chartAccessibilityValue(points: points, stat: stat))
    }

    @ChartContentBuilder
    private func bestEstimateRule(
        best: Double,
        stat: StrengthOutlookStat,
        isShown: Bool
    ) -> some ChartContent {
        if isShown {
            RuleMark(y: .value("Best estimate", best))
                .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                .foregroundStyle(Ink.tertiary.opacity(Opacity.medium))
                .annotation(position: .top, alignment: .trailing) {
                    Text("Best estimate · \(WeightFormatter.string(stat.bestE1RM, unit: unit))")
                        .font(Typography.metricMicro)
                        .foregroundStyle(Ink.tertiary)
                }
        }
    }

    private func trendLineMarks(
        points: [ExerciseProgressPoint],
        color: Color
    ) -> some ChartContent {
        ForEach(points) { point in
            LineMark(
                x: .value("Date", point.date),
                y: .value(
                    "Estimated 1RM",
                    WeightFormatter.toDisplay(point.estimated1RM, unit: unit)
                )
            )
            .interpolationMethod(.monotone)
            .lineStyle(
                StrokeStyle(
                    lineWidth: 2.5,
                    lineCap: .round,
                    lineJoin: .round
                )
            )
            .foregroundStyle(color)
        }
    }

    @ChartContentBuilder
    private func latestEstimateMarks(
        points: [ExerciseProgressPoint],
        color: Color
    ) -> some ChartContent {
        if let last = points.last {
            let value = WeightFormatter.toDisplay(last.estimated1RM, unit: unit)
            PointMark(
                x: .value("Date", last.date),
                y: .value("Estimated 1RM", value)
            )
            .symbolSize(160)
            .foregroundStyle(color.opacity(0.20))
            PointMark(
                x: .value("Date", last.date),
                y: .value("Estimated 1RM", value)
            )
            .symbolSize(58)
            .foregroundStyle(color)
        }
    }

    private var strengthYAxisMarks: some AxisContent {
        AxisMarks(values: .automatic(desiredCount: 3)) { value in
            AxisGridLine().foregroundStyle(Surface.edge)
            AxisValueLabel {
                if let amount = value.as(Double.self) {
                    Text("\(Int(amount.rounded())) \(unit.symbol)")
                        .font(Typography.metricMicro)
                        .foregroundStyle(Ink.tertiary)
                }
            }
        }
    }

    private var rangePlaceholder: some View {
        ZStack {
            VStack(spacing: 0) {
                ForEach(0 ..< 3, id: \.self) { index in
                    Rectangle()
                        .fill(Surface.edge)
                        .frame(height: 0.5)
                    if index < 2 {
                        Spacer()
                    }
                }
            }

            Text("Choose a longer range to draw this curve")
                .font(Typography.caption)
                .foregroundStyle(Ink.tertiary)
                .multilineTextAlignment(.center)
        }
        .frame(height: 190)
        .accessibilityLabel("Choose a longer range to draw the estimated strength curve")
    }

    // MARK: - Derived presentation

    private func chartDelta(_ points: [ExerciseProgressPoint]) -> Double? {
        guard let first = points.first, let last = points.last,
              first.id != last.id else { return nil }
        return last.estimated1RM - first.estimated1RM
    }

    private func yDomain(
        points: [ExerciseProgressPoint],
        additionalValue: Double?
    ) -> ClosedRange<Double> {
        var values = points.map {
            WeightFormatter.toDisplay($0.estimated1RM, unit: unit)
        }
        if let additionalValue {
            values.append(additionalValue)
        }
        guard let low = values.min(), let high = values.max() else { return 0 ... 1 }
        let minimumSpread = unit == .kg ? 5.0 : 10.0
        let spread = max(high - low, minimumSpread)
        let padding = spread * 0.14
        return max(0, low - padding) ... (high + padding)
    }

    private func confidenceTitle(_ confidence: StrengthTrendConfidence) -> String {
        confidence == .established ? "Established" : "Early read"
    }

    private func trendHeadline(_ trend: PRTrend) -> String {
        switch trend {
        case .climbing: "Strength is climbing"
        case .plateaued: "Holding steady"
        case .slipping: "Strength is trending down"
        }
    }

    private func trendTitle(_ trend: PRTrend) -> String {
        switch trend {
        case .climbing: "Climbing"
        case .plateaued: "Holding steady"
        case .slipping: "Trending down"
        }
    }

    private func trendSymbol(_ trend: PRTrend) -> String {
        switch trend {
        case .climbing: "arrow.up.right"
        case .plateaued: "arrow.right"
        case .slipping: "arrow.down.right"
        }
    }

    private func trendColor(_ trend: PRTrend) -> Color {
        switch trend {
        case .climbing: Tint.primary
        case .plateaued: Ink.secondary
        case .slipping: Tint.danger
        }
    }

    private func trendTextColor(_ trend: PRTrend) -> Color {
        trend == .climbing ? Tint.primaryText : trendColor(trend)
    }

    private func trendDetail(_ stat: StrengthOutlookStat) -> String {
        let base = if stat.isRecentE1RMHigh {
            "Your latest 1–12 rep set produced a new estimated-strength high."
        } else if stat.isLatestE1RMHigh {
            "Your latest strength estimate is still your best ever."
        } else if let days = stat.daysToE1RMHigh {
            "At this pace, you'll match your best estimate in about \(days) \(days == 1 ? "day" : "days")."
        } else {
            switch stat.trend {
            case .climbing:
                "Your recent strength estimates are moving up."
            case .plateaued:
                "Your recent strength estimates are holding in a narrow range."
            case .slipping:
                "Your recent strength estimates are moving down."
            }
        }

        if let estimateDays = stat.daysSinceLastEstimate,
           let trainedDays = stat.daysSinceLastTrained,
           trainedDays < estimateDays
        {
            return base + " Newer sets were outside 1–12 reps or lacked a comparable load."
        }
        return base
    }

    private func estimateRecencyLabel(_ days: Int?) -> String {
        guard let days else { return "Estimate date unknown" }
        switch days {
        case 0: return "Estimate today"
        case 1: return "Estimate 1d ago"
        case 2 ..< 14: return "Estimate \(days)d ago"
        case 14 ..< 70: return "Estimate \(days / 7)w ago"
        default: return "Estimate \(days / 30)mo ago"
        }
    }

    private func summaryAccessibilityLabel(
        stat: StrengthOutlookStat,
        delta: Double?
    ) -> String {
        var label = "Current estimated one-rep max, \(WeightFormatter.string(stat.currentE1RM, unit: unit))"
        if let delta {
            label += ", \(WeightFormatter.deltaString(delta, unit: unit)), \(rangeLabel.lowercased()) net change"
        }
        return label
    }

    private func chartAccessibilityValue(
        points: [ExerciseProgressPoint],
        stat: StrengthOutlookStat
    ) -> String {
        guard let first = points.first, let last = points.last else {
            return "No points in this range"
        }
        return "\(points.count) workouts, from \(WeightFormatter.string(first.estimated1RM, unit: unit)) to \(WeightFormatter.string(last.estimated1RM, unit: unit)); best estimate ever \(WeightFormatter.string(stat.bestE1RM, unit: unit))."
    }
}

// MARK: - Building-state instrument

private struct ExerciseStrengthBuildingState {
    let workouts: Int
    let spanDays: Int

    var progressLabel: String {
        "\(workouts)/\(StrengthOutlookBoard.minPoints) WORKOUTS · \(spanDays)/\(StrengthOutlookBoard.minimumSpanDays) DAYS"
    }

    func guidance(exerciseName: String) -> String {
        "Repeat \(exerciseName) for 1–12 reps until the series reaches \(StrengthOutlookBoard.minPoints) workouts across at least \(StrengthOutlookBoard.minimumSpanDays) days. Its rep-adjusted strength curve will appear here."
    }

    func accessibilityLabel(exerciseName: String) -> String {
        "Strength trend building for \(exerciseName). \(workouts) of \(StrengthOutlookBoard.minPoints) workouts and \(spanDays) of \(StrengthOutlookBoard.minimumSpanDays) days. \(guidance(exerciseName: exerciseName))"
    }
}
