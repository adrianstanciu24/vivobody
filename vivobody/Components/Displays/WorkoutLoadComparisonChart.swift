//
//  WorkoutLoadComparisonChart.swift
//  vivobody
//
//  Shared Health-inspired cumulative-load instrument for workout receipts:
//  one common scale, orange for this workout, and gray for archive average.
//

import Charts
import SwiftUI
import VivoKit

struct ReceiptReadout: View {
    let metric: WorkoutReceiptMetric
    var selectedValue: String?
    var readoutSize: CGFloat = 54

    var body: some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            HStack(spacing: Space.xs) {
                Circle().frame(width: 8, height: 8)
                Text(metric.label.uppercased()).font(.subheadline.monospaced())
            }
            .foregroundStyle(Tint.primaryText)
            HStack(alignment: .lastTextBaseline, spacing: Space.xs) {
                Text(selectedValue ?? (metric.value + (metric.qualifier ?? "")))
                    .font(.system(size: readoutSize, weight: .light)).tracking(-2)
                    .monospacedDigit()
                    .lineLimit(1).minimumScaleFactor(0.55)
                if let symbol = metric.unit {
                    Text(symbol).font(.body.monospaced()).foregroundStyle(Ink.secondary)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(metric.accessibilityLabel)
    }
}

struct WorkoutLoadComparisonChart: View {
    let comparison: WorkoutLoadComparison
    let unit: WeightUnit

    var receipt: WorkoutReceiptMetric?
    var readoutSize: CGFloat = 54
    @State private var selection: Double?

    var body: some View {
        VStack(alignment: .leading, spacing: Space.lg) {
            if let receipt {
                receiptReadouts(receipt)
            } else {
                readouts.accessibilityHidden(true)
            }
            VStack(spacing: Space.xs) {
                if receipt != nil {
                    plot
                        .chartXSelection(value: $selection)
                        .chartPlotStyle { plot in
                            plot.background { halftone }
                        }
                } else {
                    plot
                }
                HStack {
                    Text("Start")
                    Spacer()
                    if let selectedPoint {
                        Text("Progress: \(selectedPoint.progress.formatted(.percent.precision(.fractionLength(0))))")
                    }
                    Spacer()
                    Text("Finish")
                }
                .textCase(receipt == nil ? nil : .uppercase)
                .font(Typography.metricMicro)
                .foregroundStyle(Ink.secondary)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Workout load comparison")
            .accessibilityValue(accessibilityValue)
            .accessibilityIdentifier("workoutLoadComparisonChart")
        }
    }

    private var selectedPoint: WorkoutLoadPoint? {
        guard let selection else { return nil }
        return comparison.currentPoints.min { abs($0.progress - selection) < abs($1.progress - selection) }
    }

    private var averageValue: Double {
        guard let selectedPoint else { return comparison.averageTotal }
        let points = comparison.averagePoints
        guard let end = points.firstIndex(where: { $0.progress >= selectedPoint.progress }), end > 0 else { return 0 }
        let a = points[end - 1]
        let b = points[end]
        let fraction = (selectedPoint.progress - a.progress) / (b.progress - a.progress)
        return a.value + fraction * (b.value - a.value)
    }

    private func receiptReadouts(_ metric: WorkoutReceiptMetric) -> some View {
        let current = ReceiptReadout(
            metric: metric,
            selectedValue: selectedPoint.map { WeightFormatter.volumeValue($0.value, unit: unit) },
            readoutSize: readoutSize
        )
        return ViewThatFits(in: .horizontal) {
            HStack(alignment: .bottom) {
                current
                Spacer(minLength: Space.md)
                average
            }
            VStack(alignment: .leading, spacing: Space.sm) {
                current
                average
            }
        }
    }

    private var average: some View {
        VStack(alignment: .trailing, spacing: Space.xs) {
            Text("┄ ARCHIVE AVG").font(.subheadline.monospaced())
            HStack(alignment: .lastTextBaseline, spacing: Space.xs) {
                Text(WeightFormatter.volumeValue(averageValue, unit: unit)).font(.title2.monospacedDigit())
                Text(unit.symbol).font(.subheadline.monospaced())
            }
        }
        .foregroundStyle(Ink.secondary)
        .accessibilityHidden(true)
    }

    private var halftone: some View {
        Canvas { context, size in
            let width = max(0, size.width - 8)
            var grid = Path()
            for fraction in [0.0, 0.5, 1.0] {
                let y = size.height * (1 - fraction / 1.08)
                grid.move(to: CGPoint(x: 4, y: y))
                grid.addLine(to: CGPoint(x: 4 + width, y: y))
            }
            context.stroke(grid, with: .color(Ink.tertiary.opacity(0.4)), style: StrokeStyle(lineWidth: 1, dash: [2, 4]))
            var fill = Path()
            fill.move(to: CGPoint(x: 4, y: size.height))
            for point in comparison.currentPoints {
                fill.addLine(to: CGPoint(x: 4 + point.progress * width, y: size.height * (1 - point.value / comparison.scaleMaximum)))
            }
            fill.addLine(to: CGPoint(x: 4 + width, y: size.height))
            fill.closeSubpath()
            context.clip(to: fill)
            var dots = Path()
            for x in stride(from: 4.0, to: size.width, by: 5) {
                for y in stride(from: 0.0, to: size.height, by: 5) {
                    dots.addEllipse(in: CGRect(x: x, y: y, width: 2, height: 2))
                }
            }
            context.fill(dots, with: .color(Tint.primary.opacity(0.58)))
        }
    }

    private var readouts: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: Space.xxl) {
                readout(
                    label: "This workout",
                    value: comparison.currentTotal,
                    color: Tint.primaryText
                )
                Spacer(minLength: Space.sm)
                readout(
                    label: "Average",
                    value: comparison.averageTotal,
                    color: Ink.secondary
                )
            }

            VStack(alignment: .leading, spacing: Space.lg) {
                readout(
                    label: "This workout",
                    value: comparison.currentTotal,
                    color: Tint.primaryText
                )
                readout(
                    label: "Average",
                    value: comparison.averageTotal,
                    color: Ink.secondary
                )
            }
        }
    }

    private func readout(label: String, value: Double, color: Color) -> some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            HStack(spacing: Space.xs) {
                Circle()
                    .fill(color)
                    .frame(width: 8, height: 8)
                    .accessibilityHidden(true)
                Text(label)
                    .font(Typography.caption)
                    .foregroundStyle(color)
            }
            HStack(alignment: .lastTextBaseline, spacing: Space.xs) {
                Text(WeightFormatter.volumeValue(value, unit: unit))
                    .font(Typography.statValueCompact)
                    .foregroundStyle(color)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(unit.symbol)
                    .font(Typography.metricUnit)
                    .foregroundStyle(color.opacity(Opacity.emphasis))
            }
        }
    }

    private var plot: some View {
        Chart {
            ForEach(comparison.averagePoints) { point in
                LineMark(
                    x: .value("Workout progress", point.progress),
                    y: .value("Average load", displayValue(point.value)),
                    series: .value("Series", "Average")
                )
                .foregroundStyle(Ink.tertiary)
                .lineStyle(StrokeStyle(lineWidth: receipt == nil ? 3 : 2, lineCap: .round, lineJoin: .round, dash: receipt == nil ? [] : [6, 5]))
                .interpolationMethod(.linear)
            }

            ForEach(comparison.currentPoints) { point in
                LineMark(
                    x: .value("Workout progress", point.progress),
                    y: .value("This workout load", displayValue(point.value)),
                    series: .value("Series", "This workout")
                )
                .foregroundStyle(Tint.primary)
                .lineStyle(StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
                .interpolationMethod(.linear)
            }

            if let selectedPoint {
                RuleMark(x: .value("Progress", selectedPoint.progress)).foregroundStyle(Ink.secondary)
                endpoint(selectedPoint, color: Tint.primary, label: "Selected load")
            }
            if let averageEnd = comparison.averagePoints.last {
                endpoint(averageEnd, color: Ink.tertiary, label: "Average finish")
            }
            if let currentEnd = comparison.currentPoints.last {
                endpoint(currentEnd, color: Tint.primary, label: "This workout finish")
            }
        }
        .chartXScale(domain: 0 ... 1, range: .plotDimension(startPadding: 4, endPadding: 4))
        .chartYScale(domain: 0 ... displayValue(comparison.scaleMaximum))
        .chartXAxis(.hidden)
        .chartYAxis(.hidden)
        .frame(height: receipt == nil ? 126 : 112)
    }

    private func endpoint(
        _ point: WorkoutLoadPoint,
        color: Color,
        label: String
    ) -> some ChartContent {
        PointMark(
            x: .value("Progress", point.progress),
            y: .value(label, displayValue(point.value))
        )
        .foregroundStyle(color)
        .symbolSize(48)
    }

    private func displayValue(_ canonicalPounds: Double) -> Double {
        WeightFormatter.toDisplay(canonicalPounds, unit: unit)
    }

    private var accessibilityValue: String {
        let current = spokenVolume(comparison.currentTotal)
        let average = spokenVolume(comparison.averageTotal)
        let count = comparison.averageWorkoutCount
        let workoutNoun = count == 1 ? "workout" : "workouts"
        return "This workout, \(current). Average, \(average), across \(count) comparable \(workoutNoun). Lines show cumulative load from workout start to finish."
    }

    private func spokenVolume(_ canonicalPounds: Double) -> String {
        let value = Int(displayValue(canonicalPounds).rounded())
        let noun = switch (unit, value) {
        case (.lb, 1): "pound"
        case (.kg, 1): "kilogram"
        case (.lb, _): "pounds"
        case (.kg, _): "kilograms"
        }
        return "\(value) \(noun) of comparable volume"
    }
}
