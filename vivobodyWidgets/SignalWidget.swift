//
//  SignalWidget.swift
//  vivobody
//
//  Weekly set counts as solid columns, with this week in white.
//

import SwiftUI
import VivoKit
import WidgetKit

struct SignalWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetShared.weekKind, provider: boardProvider) { entry in
            SignalView(board: entry.snapshot, date: entry.date)
                .widgetURL(URL(string: "vivobody://insights"))
        }
        .configurationDisplayName("Training Weeks")
        .description("Sets you finished each week. This week is white.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular, .accessoryInline])
        .contentMarginsDisabled()
    }
}

struct SignalView: View {
    let board: TrainingBoard
    let date: Date
    @Environment(\.widgetFamily) private var family

    var body: some View {
        let weeks = board.weeks(family == .systemSmall ? 8 : 12, ending: date)
        let total = weeks.reduce(0) { $0 + $1.workouts }
        let current = weeks.last?.workouts ?? 0
        let spoken = String(localized: "\(total) workouts in \(weeks.count) weeks. \(weeks.last?.sets ?? 0) sets this week")
        switch family {
        case .accessoryInline:
            Text(current == 1 ? "1 workout this week" : "\(current) workouts this week")
        case .accessoryCircular:
            WeekRing(board: board, date: date, count: current)
                .containerBackground(for: .widget) { Color.clear }
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 4) {
                Text("\(total) in \(weeks.count) weeks").font(.system(size: 16, weight: .semibold)).tracking(-0.3)
                    .lineLimit(1).minimumScaleFactor(0.7)
                WeekColumns(weeks: weeks, gap: 4, others: .white.opacity(0.65), current: .white)
            }
            .containerBackground(for: .widget) { Color.clear }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(spoken)
        case .systemMedium:
            WidgetPlate(design: .mediumPlate) { plate in
                let width: CGFloat = 196
                let left = plate.size.width - 16 - width
                ZStack(alignment: .topLeading) {
                    WeekColumns(weeks: weeks, gap: 4, others: plate.ink.opacity(plate.printed ? 1 : 0.5), current: Ink.studio)
                        .frame(width: width, height: 112)
                        .offset(x: left, y: 22)
                    ForEach(monthLabels(weeks), id: \.index) { label in
                        Text(label.name).font(plate.label(12, .semibold)).fixedSize()
                            .offset(x: left + CGFloat(label.index) * (width + 4) / CGFloat(weeks.count), y: 143)
                    }
                    Text("\(weeks.count) weeks").pinned(.topLeading, y: 15)
                    PressType(text: total.formatted(), size: 92, width: 130, origin: CGPoint(x: 10, y: plate.size.height - 46))
                        .widgetAccentable()
                    Text(total == 1 ? "workout" : "workouts").pinned(.bottomLeading, y: 15)
                }
                .font(plate.label(14, .semibold)).tracking(-0.3)
                .foregroundStyle(plate.ink)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(spoken)
            } background: {
                SignalBands()
            }
        default:
            WidgetPlate(design: .smallPlate) { plate in
                ZStack(alignment: .topLeading) {
                    WeekColumns(weeks: weeks, gap: 4, others: plate.ink.opacity(plate.printed ? 1 : 0.5), current: Ink.studio)
                        .frame(width: plate.size.width - 32, height: 66)
                        .offset(x: 16, y: 16)
                    PressType(text: total.formatted(), size: 52, width: 140, origin: CGPoint(x: 12, y: plate.size.height - 39))
                        .widgetAccentable()
                    Text(total == 1 ? "workout in \(weeks.count) weeks" : "workouts in \(weeks.count) weeks")
                        .font(plate.label(13, .semibold)).tracking(-0.3)
                        .pinned(.bottomLeading)
                }
                .foregroundStyle(plate.ink)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(spoken)
            } background: {
                SignalBands()
            }
        }
    }

    private struct MonthLabel {
        let index: Int
        let name: String
    }

    /// A month is named under the week it starts in. The oldest week carries its
    /// own month when the next name leaves room.
    private func monthLabels(_ weeks: [TrainingWeek]) -> [MonthLabel] {
        let calendar = Calendar.current
        var labels: [MonthLabel] = []
        for (index, week) in weeks.enumerated() {
            guard let end = calendar.date(byAdding: .day, value: 6, to: week.start) else { continue }
            if calendar.component(.day, from: end) <= 7 {
                labels.append(MonthLabel(index: index, name: end.formatted(.dateTime.month(.abbreviated))))
            }
        }
        if let first = weeks.first, (labels.first?.index ?? weeks.count) >= 3 {
            labels.insert(MonthLabel(index: 0, name: first.start.formatted(.dateTime.month(.abbreviated))), at: 0)
        }
        return labels.filter { $0.index <= weeks.count - 2 }
    }
}

struct WeekColumns: View {
    let weeks: [TrainingWeek]
    let gap: CGFloat
    let others: Color
    let current: Color

    var body: some View {
        let peak = CGFloat(max(1, weeks.map(\.sets).max() ?? 1))
        GeometryReader { proxy in
            HStack(alignment: .bottom, spacing: gap) {
                ForEach(weeks.indices, id: \.self) { index in
                    let week = weeks[index]
                    let isCurrent = index == weeks.count - 1
                    RoundedRectangle(cornerRadius: 1.5)
                        .fill(isCurrent ? current : others)
                        .frame(height: week.workouts == 0 ? 2 : max(4, CGFloat(week.sets) / peak * proxy.size.height))
                        .opacity(week.workouts == 0 && !isCurrent ? 0.4 : 1)
                        .widgetAccentable(isCurrent)
                }
            }
            .frame(maxHeight: .infinity, alignment: .bottom)
        }
    }
}

/// Seven days around the number of workouts this week: a stamp for a day you
/// trained, a ring for a day you planned.
private struct WeekRing: View {
    let board: TrainingBoard
    let date: Date
    let count: Int

    var body: some View {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: date)
        let start = calendar.dateInterval(of: .weekOfYear, for: date)?.start ?? today
        let planned = Set(board.routines.flatMap(\.weekdays))
        ZStack {
            AccessoryWidgetBackground()
            Canvas { context, size in
                let scale = min(size.width, size.height) / 76
                context.translateBy(x: size.width / 2, y: size.height / 2)
                context.scaleBy(x: scale, y: scale)
                for index in 0 ..< 7 {
                    guard let day = calendar.date(byAdding: .day, value: index, to: start) else { continue }
                    let angle = -CGFloat.pi / 2 + CGFloat(index) * 2 * .pi / 7
                    let center = CGPoint(x: 28 * cos(angle), y: 28 * sin(angle))
                    func disc(_ radius: CGFloat) -> Path {
                        Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: 2 * radius, height: 2 * radius))
                    }
                    if board.days.contains(where: { calendar.isDate($0.date, inSameDayAs: day) }) {
                        context.fill(CalendarDayStamp.halftone(center: center, radius: 8), with: .color(.white))
                        context.fill(disc(8 * CalendarDayStamp.core), with: .color(.white))
                    } else if day >= today, planned.contains(calendar.component(.weekday, from: day)) {
                        context.stroke(disc(4.5), with: .color(.white), lineWidth: 1.5)
                    } else {
                        context.fill(disc(2), with: .color(.white))
                    }
                }
            }
            .widgetAccentable()
            Text("\(count)").font(.system(size: 23, weight: .bold)).tracking(-0.8)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(count == 1 ? "1 workout this week" : "\(count) workouts this week")
    }
}
