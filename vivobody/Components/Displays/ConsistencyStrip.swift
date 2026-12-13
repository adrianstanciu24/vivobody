//
//  ConsistencyStrip.swift
//  vivobody
//
//  Attendance has equal weight on every trained day. Rings mark records;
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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var lit = false

    var body: some View {
        VStack(alignment: .leading, spacing: Space.xl) {
            HStack(alignment: .bottom, spacing: Space.md) {
                if typeSize.isAccessibilitySize {
                    Text(CountLabel.string(sessionCount, "workout")).font(.title2)
                } else {
                    InstrumentReadout(value: "\(sessionCount)", role: .journal, height: 42, limit: 100)
                        .foregroundStyle(Ink.primary)
                        .fixedSize()
                    Text(sessionCount == 1 ? "workout" : "workouts")
                        .font(.title3)
                }
                Spacer(minLength: 0)
                Text("Last \(days) days")
                    .instrumentCaption()
            }
            if typeSize.isAccessibilitySize || weeks > 2 {
                ForEach(Array(rows.enumerated()), id: \.offset) { index, week in
                    trace(week, offset: index * 7)
                }
            } else {
                trace(rows.flatMap(\.self), offset: 0)
            }
        }
        .onAppear { lit = true }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Training consistency")
        .accessibilityValue(accessibilitySummary)
        .accessibilityIdentifier("todayConsistencyOverview")
    }

    private func trace(_ dates: [Date], offset: Int) -> some View {
        let trained = workoutDays
        let records = prDays
        return HStack(spacing: 0) {
            ForEach(Array(dates.enumerated()), id: \.element) { index, day in
                let isToday = day == todayStart
                VStack(spacing: Space.sm) {
                    Text(weekdayInitial(day))
                        .foregroundStyle(Ink.tertiary)
                    AttendanceSignal(trained: trained.contains(day), record: records.contains(day))
                        .opacity(lit || reduceMotion ? 1 : 0)
                        .animation(reduceMotion ? nil : .easeOut(duration: 0.32).delay(Double(index + offset) * 0.024), value: lit)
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
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        let dark = scheme == .dark
        let highContrast = contrast == .increased
        Canvas { context, size in
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let axis = highContrast ? 0.6 : 0.25
            context.fill(Path(CGRect(x: 0, y: center.y, width: size.width, height: 0.6)),
                         with: .color(Ink.tertiary.opacity(axis)))
            for row in -8 ... 8 {
                let y = center.y + CGFloat(row) * 4
                context.fill(Path(ellipseIn: CGRect(x: center.x - 0.7, y: y - 0.7, width: 1.4, height: 1.4)),
                             with: .color(Ink.tertiary.opacity(axis)))
            }
            guard trained else {
                context.fill(Path(CGRect(x: center.x - 3, y: center.y - 0.7, width: 6, height: 1.4)),
                             with: .color(Ink.tertiary))
                return
            }

            let glow = Gradient(colors: [.clear, Tint.primary.opacity(0.24), .clear])
            context.fill(Path(CGRect(origin: .zero, size: size)),
                         with: .linearGradient(glow, startPoint: .init(x: 0, y: 0), endPoint: .init(x: 0, y: size.height)))
            let pitch = min(4, size.width / 6)
            for row in -8 ... 8 {
                for column in -2 ... 2 {
                    let energy = max(0, 1 - hypot(Double(row) / 9, Double(column) / 3))
                    let radius = (0.38 + energy * 1.62) * pitch / 4
                    let x = center.x + CGFloat(column) * pitch
                    let y = center.y + CGFloat(row) * 4
                    let ink = dark
                        ? Color(red: 1, green: 0.23 + energy * 0.47, blue: 0.06 + energy * 0.18)
                        : Color(red: 0.88 - energy * 0.15, green: 0.29, blue: 0.02)
                    context.fill(Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)),
                                 with: .color(ink.opacity(0.48 + energy * 0.52)))
                }
            }
            if record {
                let ring = Path(ellipseIn: CGRect(x: center.x - 6, y: center.y - 6, width: 12, height: 12))
                context.fill(ring, with: .color(Surface.instrument))
                context.stroke(ring, with: .color(Tint.primaryText), lineWidth: 1)
            }
            context.fill(Path(ellipseIn: CGRect(x: center.x - 2.5, y: center.y - 2.5, width: 5, height: 5)),
                         with: .color(record ? Ink.primary : Tint.primary))
        }
        .frame(height: 74)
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
