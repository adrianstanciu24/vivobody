//  StreakCalendar.swift
//  Only in-month dates occupy the print grid; a training day belongs to one month even across week boundaries.

import SwiftUI
import VivoKit

struct StreakCalendar: View {
    let workoutDays: Set<Date>
    let monthWorkoutCount: Int
    var prDates: Set<Date> = []
    var month: Date = .init()
    var fillColor: Color = Tint.primary
    var loading = false
    var printed = false

    @Environment(\.calendar) private var calendar
    @Environment(\.dynamicTypeSize) private var typeSize

    private var ink: Color {
        printed ? .black : Ink.studio
    }

    var body: some View {
        let start = calendar.dateInterval(of: .month, for: month)?.start ?? month
        let offset = (calendar.component(.weekday, from: start) - calendar.firstWeekday + 7) % 7
        let count = calendar.range(of: .day, in: .month, for: start)?.count ?? 0
        let records = Set(prDates.map { calendar.startOfDay(for: $0) })
        let today = calendar.startOfDay(for: .now)

        VStack(spacing: 0) {
            header
            Rectangle().fill(ink.opacity(printed ? 0.85 : 0.25)).frame(height: 1)
            HStack(spacing: 0) {
                ForEach(WeekdayLabels.ordered(calendar), id: \.self) { weekday in
                    Text(WeekdayLabels.veryShort(weekday, calendar))
                        .font(.caption.monospaced().bold())
                        .frame(maxWidth: .infinity)
                }
            }
            .foregroundStyle(printed ? Color.black : Ink.secondary)
            .padding(.vertical, Space.sm)
            .accessibilityHidden(true)
            ForEach(0 ..< ((offset + count + 6) / 7), id: \.self) { row in
                HStack(spacing: 0) {
                    ForEach(0 ..< 7, id: \.self) { column in
                        let index = row * 7 + column - offset
                        if (0 ..< count).contains(index),
                           let date = calendar.date(byAdding: .day, value: index, to: start)
                        {
                            let day = calendar.startOfDay(for: date)
                            dayLabel(day, today: today, record: records.contains(day))
                        } else {
                            Color.clear.frame(maxWidth: .infinity)
                        }
                    }
                }
                .frame(height: Space.tapMin)
            }
        }
        .frame(maxWidth: 480)
        .padding(.horizontal, Space.md)
    }

    private var header: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Space.xs))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: Space.sm))
        return layout {
            HStack(alignment: .firstTextBaseline, spacing: Space.xs) {
                Text(month.formatted(.dateTime.month(.wide)).uppercased())
                    .font(.title2.bold())
                    .tracking(-0.9)
                Text(month.formatted(.dateTime.year()))
                    .font(.caption.monospaced())
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(month.formatted(.dateTime.month(.wide).year()))
            .accessibilityAddTraits(.isHeader)
            if !loading {
                let label = CountLabel.string(monthWorkoutCount, "training day")
                Text(label.uppercased())
                    .font(.caption.monospaced().weight(.medium))
                    .foregroundStyle(printed ? Color.black : Tint.primaryText)
                    .accessibilityLabel(label)
                    .accessibilityIdentifier("consistencyTrainingDays")
            }
        }
        .foregroundStyle(ink)
        .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
        .minimumScaleFactor(0.65)
        .padding(.bottom, Space.sm)
    }

    private func dayLabel(_ date: Date, today: Date, record: Bool) -> some View {
        let trained = workoutDays.contains(date)
        let isToday = date == today
        let stampInk = printed ? Color.black : fillColor
        let numberInk = isToday ? Color.black : trained ? (printed ? Color.orange : Tint.onAccent) : ink
        let dateLabel = date.formatted(.dateTime.month(.wide).day())
        let status = trained ? "workout" : date > today ? "upcoming" : "rest"
        return Text(date.formatted(.dateTime.day()))
            .font(.system(size: 18, weight: trained ? .bold : date > today ? .regular : .medium))
            .tracking(-0.7)
            .foregroundStyle(numberInk)
            .frame(width: 36, height: 36)
            .background {
                CalendarDayStamp(trained: trained, isToday: isToday, ink: stampInk)
            }
            .overlay(alignment: .topTrailing) {
                if record {
                    Image(systemName: "star.fill").font(.system(size: 9)).foregroundStyle(ink)
                }
            }
            .opacity(loading ? 0.25 : 1)
            .frame(maxWidth: .infinity)
            .accessibilityLabel((isToday ? "Today, " : "") + dateLabel + ", " + status + (record ? ", personal record" : ""))
            .accessibilityHidden(loading)
    }
}
