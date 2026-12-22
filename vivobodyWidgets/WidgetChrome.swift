import Charts
import SwiftUI
import VivoKit
import WidgetKit

extension View {
    func widgetBackground(print: Bool = false) -> some View {
        environment(\.colorScheme, .dark)
            .containerBackground(for: .widget) {
                if print {
                    HistoryPrintBackground()
                } else {
                    Surface.background
                }
            }
    }

    func notation() -> some View {
        font(.system(size: 10, weight: .semibold, design: .monospaced))
            .tracking(0.6)
            .textCase(.uppercase)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
    }
}

struct WidgetCardHeader: View {
    let title: String
    let timeframe: String

    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: Space.xs) {
                Text(title)
                Spacer(minLength: 0)
                Text(timeframe)
            }
            .notation()
            Rectangle().frame(height: 1)
        }
        .accessibilityElement(children: .combine)
    }
}

struct HeatmapCell: View {
    let level: Int
    @Environment(\.widgetRenderingMode) private var mode

    var body: some View {
        Rectangle()
            .fill(mode == .fullColor && level > 0 ? Tint.primary : .white)
            .opacity([0.13, 0.35, 0.55, 0.78, 1][min(max(level, 0), 4)])
            .widgetAccentable(level > 0)
    }
}

struct ConsistencyHeatmapGrid: View {
    let weeks: [[ConsistencyDaySnapshot]]

    var body: some View {
        HStack(spacing: 2) {
            ForEach(weeks.indices, id: \.self) { week in
                VStack(spacing: 2) {
                    ForEach(0 ..< 7, id: \.self) { index in
                        if weeks[week].indices.contains(index) {
                            let day = weeks[week][index]
                            HeatmapCell(level: day.level)
                                .opacity(day.isInRange ? 1 : 0.28)
                                .overlay {
                                    if day.isToday {
                                        Rectangle().strokeBorder(Ink.primary, lineWidth: 1)
                                    }
                                }
                        } else {
                            Color.clear
                        }
                    }
                }
            }
        }
        .accessibilityElement(children: .ignore)
    }
}

struct WeeklyVolumeSparkline: View {
    let values: [Int]

    var body: some View {
        Chart(values.indices, id: \.self) { week in
            LineMark(x: .value("Week", week), y: .value("Sets", values[week]))
                .lineStyle(StrokeStyle(lineWidth: 1.5))
                .foregroundStyle(Ink.primary)
        }
        .chartXAxis(.hidden)
        .chartYAxis(.hidden)
        .frame(height: 20)
        .accessibilityLabel("Weekly volume trend")
    }
}

struct HeatmapLegend: View {
    var body: some View {
        HStack(spacing: 3) {
            Text("Less")
            ForEach(0 ... 4, id: \.self) { level in
                HeatmapCell(level: level).frame(width: 7, height: 7)
            }
            Text("More")
        }
        .notation()
        .foregroundStyle(Ink.secondary)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Heatmap legend: less to more training")
    }
}

extension Double {
    var widgetOneDecimal: String {
        formatted(.number.precision(.fractionLength(1)).grouping(.never))
    }
}

enum WidgetFormat {
    static var weightUnit: WidgetWeightUnit {
        let raw = UserDefaults(suiteName: WidgetShared.appGroup)?
            .string(forKey: WidgetShared.weightUnitKey) ?? WidgetWeightUnit.lb.rawValue
        return WidgetWeightUnit(rawValue: raw) ?? .lb
    }

    static func volumeValue(_ lb: Double) -> String {
        let display = SharedWeightFormatter.toDisplay(lb, unit: weightUnit)
        if display >= 10000 {
            let k = display / 1000
            return k.truncatingRemainder(dividingBy: 1) == 0
                ? "\(Int(k))k"
                : "\(k.widgetOneDecimal)k"
        }
        return Int(display.rounded()).formatted(.number)
    }

    static var volumeUnit: String {
        weightUnit.symbol
    }
}
