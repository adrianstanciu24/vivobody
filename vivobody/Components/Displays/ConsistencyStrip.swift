//
//  ConsistencyStrip.swift
//  vivobody
//
//  Attendance has equal weight on every trained day. Trophies mark records;
//  VoiceOver reads one chronological summary instead of fourteen cells.
//

import SwiftUI
import VivoKit

struct ConsistencyStrip: View {
    let workoutDates: Set<Date>
    var prDates: Set<Date> = []
    /// How many trailing weeks the strip covers, the current one last.
    var weeks: Int = 2
    var today: Date = .init()

    private var calendar: Calendar {
        .current
    }

    private var todayStart: Date {
        calendar.startOfDay(for: today)
    }

    private var days: Int {
        weeks * 7
    }

    /// Trailing days split a week to a row, oldest row first, today the
    /// last cell of the last row. Because each row steps a whole week,
    /// every column holds one weekday all the way down.
    private var rows: [[Date]] {
        let all: [Date] = (0 ..< days).reversed().compactMap {
            calendar.date(byAdding: .day, value: -$0, to: todayStart)
        }
        return stride(from: 0, to: all.count, by: 7).map {
            Array(all[$0 ..< min($0 + 7, all.count)])
        }
    }

    private var workoutDays: Set<Date> {
        Set(workoutDates.map { calendar.startOfDay(for: $0) })
    }

    private var prDays: Set<Date> {
        Set(prDates.map { calendar.startOfDay(for: $0) })
    }

    private var trainingDays: [Date] {
        rows.flatMap(\.self).filter { workoutDays.contains($0) }
    }

    private var sessionCount: Int {
        guard let firstDay = rows.first?.first,
              let lastDay = rows.last?.last,
              let dayAfterLast = calendar.date(byAdding: .day, value: 1, to: lastDay)
        else { return 0 }

        return workoutDates.count(where: { date in
            date >= firstDay && date < dayAfterLast
        })
    }

    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .largeTitle) private var countSize: CGFloat = 50

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Space.xs))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: Space.sm))
        let weeksLayout = typeSize.isAccessibilitySize || weeks > 2
            ? AnyLayout(VStackLayout(spacing: Space.lg))
            : AnyLayout(HStackLayout(spacing: Space.sm))
        VStack(alignment: .leading, spacing: Space.lg) {
            layout {
                if typeSize.isAccessibilitySize {
                    Text(CountLabel.string(sessionCount, "workout"))
                        .font(.system(.title2, design: .rounded, weight: .semibold))
                } else {
                    Text("\(sessionCount)")
                        .font(.system(size: countSize, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.65)
                    Text(sessionCount == 1 ? "workout" : "workouts")
                        .font(.title3)
                    Spacer(minLength: 0)
                }
                Text("Last \(days) days")
                    .instrumentCaption()
            }
            .foregroundStyle(Ink.primary)
            weeksLayout {
                ForEach(rows, id: \.self) { week in
                    trace(week)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Training consistency")
        .accessibilityValue(accessibilitySummary)
        .accessibilityIdentifier("todayConsistencyOverview")
    }

    private func trace(_ dates: [Date]) -> some View {
        let trained = workoutDays
        let records = prDays
        return HStack(spacing: 0) {
            ForEach(dates, id: \.self) { day in
                let isToday = day == todayStart
                VStack(spacing: Space.sm) {
                    Text(weekdayInitial(day))
                        .foregroundStyle(Ink.tertiary)
                    AttendanceSignal(trained: trained.contains(day), record: records.contains(day))
                    Text(day, format: .dateTime.day())
                        .foregroundStyle(isToday ? Tint.primaryText : Ink.secondary)
                        .overlay(alignment: .bottom) {
                            if isToday {
                                Capsule().fill(Tint.primaryText).frame(width: 12, height: 1.5).offset(y: 5)
                            }
                        }
                }
                .font(.system(.caption, design: .monospaced, weight: .medium))
                .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
                .frame(maxWidth: .infinity)
            }
        }
    }

    private func weekdayInitial(_ day: Date) -> String {
        let symbols = calendar.veryShortWeekdaySymbols
        let index = calendar.component(.weekday, from: day) - 1
        return symbols.indices.contains(index) ? symbols[index] : ""
    }

    private func dayLabel(_ day: Date, isToday: Bool) -> String {
        isToday ? "Today" : day.formatted(.dateTime.weekday(.wide).month(.wide).day())
    }

    private var accessibilitySummary: String {
        let count = "\(CountLabel.string(sessionCount, "workout")) in the last \(days) days"
        guard !trainingDays.isEmpty else { return count }

        let dates = trainingDays.map { day in
            let date = dayLabel(day, isToday: day == todayStart)
            return prDays.contains(day) ? "\(date), personal record" : date
        }
        return "\(count). Training days: \(dates.joined(separator: "; "))"
    }
}

private struct AttendanceSignal: View {
    let trained: Bool
    let record: Bool
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        Canvas { context, size in
            let width = min(18, size.width * 0.72)
            let x = (size.width - width) / 2
            let pitch = size.height / 12
            let floor = contrast == .increased ? 0.6 : 0.18
            for step in 0 ..< 12 {
                let y = CGFloat(step) * pitch
                let heat = Double(step) / 11
                let color = trained
                    ? Tint.primaryText.opacity(floor + (1 - floor) * heat)
                    : Ink.tertiary.opacity(floor)
                let tickWidth = trained || step == 11 ? width : 1.5
                let mark = CGRect(x: (size.width - tickWidth) / 2, y: y,
                                  width: tickWidth, height: trained ? pitch - 1 : 1.5)
                context.fill(Path(mark), with: .color(color))
            }
            if trained {
                let edge = CGRect(x: x, y: size.height - 2, width: width, height: 2)
                context.fill(Path(edge), with: .color(Tint.primaryText))
            }
        }
        .frame(height: 48)
        .padding(.top, 15)
        .overlay(alignment: .top) {
            if trained, record {
                Image(systemName: "trophy.fill")
                    .font(.system(size: 11))
                    .foregroundStyle(Ink.primary)
            }
        }
    }
}

#Preview("Two weeks") {
    let calendar = Calendar.current
    let today = calendar.startOfDay(for: Date())
    let trained = [0, 1, 3, 5, 6, 9, 12].compactMap {
        calendar.date(byAdding: .day, value: -$0, to: today)
    }
    VStack {
        ConsistencyStrip(
            workoutDates: Set(trained),
            prDates: Set(trained.prefix(1))
        )
        .padding(Space.xl)
    }
    .padding(Space.gutter)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(Color.black)
    .preferredColorScheme(.dark)
}
