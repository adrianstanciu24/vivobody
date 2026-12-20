//
//  StreakCalendar.swift
//  vivobody
//
//  The streak isn't a number with a flame next to it. It's a quiet
//  calendar of filled circles — one dot per workout day, an empty
//  outline on rest days, a ring around today. No shame for misses;
//  just the truth of the record.
//
//  Use:
//      StreakCalendar(workoutDays: dates, monthWorkoutCount: count)
//

import SwiftUI
import VivoKit

struct StreakCalendar: View {
    /// Dates are already normalized to calendar-day boundaries by the
    /// analytics worker, so every grid cell performs one set lookup.
    let workoutDays: Set<Date>
    let monthWorkoutCount: Int
    var prDates: Set<Date> = []
    var month: Date = .init()
    var fillColor: Color = Tint.primary
    var loading = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let cellWidth: CGFloat = 48
    private let dotSize: CGFloat = 36
    private let rowSpacing: CGFloat = 6

    private var calendar: Calendar {
        .current
    }

    private var monthStart: Date {
        calendar.dateInterval(of: .month, for: month)?.start ?? month
    }

    private var monthEnd: Date {
        calendar.dateInterval(of: .month, for: month)?.end ?? month
    }

    private var prDays: Set<Date> {
        Set(prDates.map { calendar.startOfDay(for: $0) })
    }

    private var monthLabel: String {
        month.formatted(.dateTime.month(.wide).year())
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.xl) {
            header

            VStack(spacing: rowSpacing) {
                weekdayRow
                ForEach(weeks.indices, id: \.self) { rowIndex in
                    HStack(spacing: 0) {
                        ForEach(weeks[rowIndex].indices, id: \.self) { col in
                            let cell = weeks[rowIndex][col]
                            let dayStart = calendar.startOfDay(for: cell.date)
                            let isWorkoutDay = workoutDays.contains(dayStart)
                            let isPRDay = prDays.contains(dayStart)
                            if loading {
                                Circle()
                                    .fill(Surface.cardTint)
                                    .frame(width: dotSize, height: dotSize)
                                    .frame(width: cellWidth)
                                    .opacity(cell.isInMonth ? 1 : 0)
                                    .accessibilityHidden(true)
                            } else {
                                DayDot(
                                    day: calendar.component(.day, from: cell.date),
                                    isWorkout: isWorkoutDay,
                                    isInMonth: cell.isInMonth,
                                    isToday: calendar.isDateInToday(cell.date),
                                    isPast: dayStart < calendar.startOfDay(for: Date()),
                                    isPR: isPRDay,
                                    fillColor: fillColor,
                                    size: dotSize
                                )
                                .frame(width: cellWidth)
                                .accessibilityElement(children: .ignore)
                                .accessibilityLabel(dayAccessibilityLabel(
                                    date: cell.date,
                                    isWorkout: isWorkoutDay,
                                    isPR: isPRDay,
                                    isInMonth: cell.isInMonth
                                ))
                            }
                        }
                    }
                }
            }

            if loading {
                InstrumentLoading(label: "Reading history")
                    .frame(width: cellWidth * 7)
            } else {
                metadata
            }
        }
        .animation(reduceMotion ? nil : .spring(response: 0.4, dampingFraction: 0.82), value: month)
    }

    private var header: some View {
        Text(monthLabel)
            .font(Typography.title)
            .foregroundStyle(Ink.primary)
            .contentTransition(.opacity)
    }

    private var weekdayRow: some View {
        HStack(spacing: 0) {
            ForEach(Array(weekdaySymbols.enumerated()), id: \.offset) { _, symbol in
                Text(symbol)
                    .font(Typography.caption)
                    .foregroundStyle(Ink.tertiary)
                    .frame(width: cellWidth)
            }
        }
        .padding(.bottom, 2)
        .accessibilityHidden(true)
    }

    private var metadata: some View {
        HStack(spacing: 4) {
            DigitTicker(
                value: Double(monthWorkoutCount),
                font: Typography.sectionLabel,
                color: Ink.secondary
            )
            Text(monthWorkoutCount == 1 ? "workout" : "workouts")
                .font(Typography.sectionLabel)
                .foregroundStyle(Ink.secondary)
        }
    }

    // MARK: - Grid math

    /// VoiceOver label for a single calendar day: "[month] [day], [workout/rest], [PR if applicable]".
    /// Out-of-month days are announced with just the date so they don't
    /// clutter the calendar's actual month.
    private func dayAccessibilityLabel(date: Date, isWorkout: Bool, isPR: Bool, isInMonth: Bool) -> String {
        var parts = [date.formatted(.dateTime.month(.wide).day())]
        if isInMonth {
            parts.append(isWorkout ? "workout" : "rest")
            if isPR {
                parts.append("personal record")
            }
        }
        return parts.joined(separator: ", ")
    }

    private struct DayCell {
        let date: Date
        let isInMonth: Bool
    }

    private var weekdaySymbols: [String] {
        // Rotate veryShortWeekdaySymbols (Sunday-first) to start at
        // the calendar's firstWeekday so Monday-first locales see
        // M-T-W-T-F-S-S instead of S-M-T-W-T-F-S.
        let symbols = calendar.veryShortWeekdaySymbols
        let offset = calendar.firstWeekday - 1
        return Array(symbols[offset...]) + Array(symbols[..<offset])
    }

    private var weeks: [[DayCell]] {
        // Align the grid to the calendar's firstWeekday so the
        // leading padding matches the weekday header row.
        let firstWeekday = calendar.firstWeekday
        let weekday = calendar.component(.weekday, from: monthStart)
        let leadingPadding = (weekday - firstWeekday + 7) % 7
        let daysInMonth = calendar.range(of: .day, in: .month, for: month)?.count ?? 30
        let totalCells = ((leadingPadding + daysInMonth + 6) / 7) * 7

        guard let gridStart = calendar.date(byAdding: .day, value: -leadingPadding, to: monthStart) else {
            return []
        }

        var all: [DayCell] = []
        for i in 0 ..< totalCells {
            guard let d = calendar.date(byAdding: .day, value: i, to: gridStart) else { continue }
            let inMonth = d >= monthStart && d < monthEnd
            all.append(DayCell(date: d, isInMonth: inMonth))
        }

        return stride(from: 0, to: all.count, by: 7).map { Array(all[$0 ..< min($0 + 7, all.count)]) }
    }
}

// MARK: - DayDot

private struct DayDot: View {
    let day: Int
    let isWorkout: Bool
    let isInMonth: Bool
    let isToday: Bool
    let isPast: Bool
    let isPR: Bool
    let fillColor: Color
    let size: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var overdrive = false

    private var shouldPulse: Bool {
        isPR && !reduceMotion
    }

    var body: some View {
        ZStack {
            Circle()
                .fill(dotFillColor)
                .scaleEffect(reduceMotion ? 1.0 : dotFillScale)
                .opacity(dotFillOpacity)
                .brightness(overdrive ? 0.28 : 0)
                .shadow(color: overdrive ? fillColor.opacity(0.6) : .clear, radius: overdrive ? 6 : 0)

            Circle()
                .stroke(strokeColor, lineWidth: strokeWidth)

            Text("\(day)")
                .font(Typography.metricMicro)
                .foregroundStyle(numberColor)
        }
        .frame(width: size, height: size)
        .opacity(isInMonth ? 1.0 : 0.18)
        .phaseAnimator(shouldPulse ? [false, true] : [false]) { content, pulse in
            let isBright = shouldPulse && pulse
            content
                .scaleEffect(isBright ? 1.06 : 1.0)
                .shadow(
                    color: isBright ? fillColor.opacity(0.35) : .clear,
                    radius: isBright ? 8 : 0
                )
        } animation: { _ in
            shouldPulse ? .easeInOut(duration: 1.2) : nil
        }
        .onAppear {
            if isWorkout, !reduceMotion {
                fireOverdrive()
            }
        }
        .onChange(of: isWorkout) { _, lit in
            if lit, !reduceMotion {
                fireOverdrive()
            }
        }
        .animation(reduceMotion ? nil : .spring(response: 0.45, dampingFraction: 0.75), value: isWorkout)
    }

    private func fireOverdrive() {
        withAnimation(.easeOut(duration: 0.09)) { overdrive = true }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(130))
            withAnimation(.easeOut(duration: 0.7)) { overdrive = false }
        }
    }

    /// Workout days fill bright orange; past rest days fill dim so
    /// they read as "gone, missed"; today and future rest days stay
    /// clear (the ring carries the shape).
    private var dotFillColor: Color {
        if isWorkout {
            return fillColor
        }
        if isPast {
            return Surface.edge
        }
        return .clear
    }

    private var dotFillScale: CGFloat {
        isWorkout || isPast ? 1.0 : 0.6
    }

    private var dotFillOpacity: Double {
        isWorkout || isPast ? 1.0 : 0.0
    }

    /// Today wears an accent ring; future rest days keep the hairline
    /// ring; trained and past rest days need no ring (the fill carries
    /// the shape).
    private var strokeColor: Color {
        if isToday {
            return fillColor
        }
        if isWorkout {
            return Color.clear
        }
        if isPast {
            return Color.clear
        }
        return Surface.edge
    }

    private var strokeWidth: CGFloat {
        isToday ? 1.5 : 1
    }

    private var numberColor: Color {
        if isWorkout {
            return Tint.onAccent.opacity(Opacity.strong)
        }
        return isInMonth ? Ink.secondary : Ink.tertiary
    }
}
