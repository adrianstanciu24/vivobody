//
//  HistoryComponents.swift
//  vivobody
//
//  Calendar stamps group by local completion day, the same date used by the receipt.
//

import SwiftUI
import VivoKit

struct HistoryCalendar: View {
    let month: DateInterval
    let today: Date
    let earliest: Date
    let counts: [Date: Int]
    let showsTitle: Bool
    let topInset: CGFloat
    @Binding var browsedMonth: Date?
    @Binding var selectedDay: Date?

    @Environment(\.calendar) private var calendar
    @Environment(\.layoutDirection) private var direction
    @Environment(\.colorSchemeContrast) private var contrast
    @State private var width: CGFloat = 360

    private let calendarScale: CGFloat = 0.7
    private let amber = Color(red: 0.92, green: 0.62, blue: 0.06)

    private var cell: CGFloat {
        showsTitle ? max(44, min(62, width * 0.93 / 7)) : 44
    }

    private var inset: CGFloat {
        max(0, min(width * 0.035, (width - 308) / 2))
    }

    private var canGoBack: Bool {
        earliest < month.start
    }

    private var canGoForward: Bool {
        today >= month.end
    }

    var body: some View {
        VStack(spacing: 0) {
            if showsTitle {
                Text("HISTORY")
                    .font(.system(size: min(114, width * 0.226), weight: .bold))
                    .tracking(-width * 0.012)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityLabel("History")
                    .accessibilityAddTraits(.isHeader)
            }
            controls
            Rectangle().frame(height: 1)
            weekdays
            days
        }
        .frame(maxWidth: 480)
        .padding(.horizontal, inset)
        .padding(.top, topInset + (showsTitle ? 6 : 0))
        .padding(.bottom, showsTitle ? 12 : 7)
        .frame(maxWidth: .infinity)
        .foregroundStyle(.black)
        .background {
            ZStack {
                LinearGradient(stops: [
                    .init(color: Color(red: 0.86, green: 0.47, blue: 0.02), location: 0),
                    .init(color: Color(red: 0.85, green: 0.42, blue: 0.02), location: 0.55),
                    .init(color: Color(red: contrast == .increased ? 0.96 : 0.82, green: 0.34, blue: 0.02), location: 0.95),
                    .init(color: Color(red: 0.50, green: 0.14, blue: 0.02), location: 1),
                ], startPoint: .top, endPoint: .bottom)
                EllipticalGradient(colors: [Color(red: 1, green: 0.77, blue: 0.10), .clear],
                                   center: .top, endRadiusFraction: 0.74)
                Image(uiImage: Self.grain).resizable(resizingMode: .tile).opacity(0.08)
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .simultaneousGesture(DragGesture(minimumDistance: 30).onEnded { value in
            let offset = value.translation
            guard abs(offset.width) > max(55, 2 * abs(offset.height)) else { return }
            move((offset.width > 0) == (direction == .leftToRight) ? -1 : 1)
        })
    }

    private static let grain = UIGraphicsImageRenderer(size: CGSize(width: 64, height: 64)).image { renderer in
        for x in 0 ..< 64 {
            for y in 0 ..< 64 {
                UIColor(white: 0, alpha: .random(in: 0 ... 1)).setFill()
                renderer.fill(CGRect(x: x, y: y, width: 1, height: 1))
            }
        }
    }

    private var controls: some View {
        HStack(spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(month.start.formatted(.dateTime.month(.wide)).uppercased())
                    .font(.title.bold()).tracking(-1)
                Text(month.start.formatted(.dateTime.year()))
                    .font(.subheadline.monospaced())
            }
            .lineLimit(1)
            .minimumScaleFactor(0.55)
            .scaleEffect(calendarScale, anchor: .leading)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(month.start.formatted(.dateTime.month(.wide).year()))
            .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            Button("Previous month", systemImage: "chevron.backward") { move(-1) }
                .disabled(!canGoBack)
            Button("Next month", systemImage: "chevron.forward") { move(1) }
                .disabled(!canGoForward)
        }
        .labelStyle(.iconOnly)
        .buttonStyle(MonthButtonStyle())
    }

    private func move(_ step: Int) {
        guard step < 0 ? canGoBack : canGoForward,
              let target = calendar.date(byAdding: .month, value: step, to: month.start) else { return }
        selectedDay = nil
        browsedMonth = calendar.isDate(target, equalTo: today, toGranularity: .month) ? nil : target
    }

    private var weekdays: some View {
        HStack(spacing: 0) {
            ForEach(WeekdayLabels.ordered(calendar), id: \.self) { day in
                Text(WeekdayLabels.veryShort(day, calendar))
                    .font(.caption.monospaced().bold())
                    .scaleEffect(calendarScale)
                    .frame(maxWidth: .infinity)
            }
        }
        .padding(.vertical, 4)
        .accessibilityHidden(true)
    }

    private var days: some View {
        let offset = (calendar.component(.weekday, from: month.start) - calendar.firstWeekday + 7) % 7
        let count = calendar.range(of: .day, in: .month, for: month.start)?.count ?? 0
        return VStack(spacing: 0) {
            ForEach(0 ..< ((offset + count + 6) / 7), id: \.self) { row in
                HStack(spacing: 0) {
                    ForEach(0 ..< 7, id: \.self) { column in
                        let index = row * 7 + column - offset
                        if (0 ..< count).contains(index),
                           let date = calendar.date(byAdding: .day, value: index, to: month.start)
                        {
                            day(calendar.startOfDay(for: date))
                        } else {
                            Color.clear.frame(maxWidth: .infinity)
                        }
                    }
                }
                .frame(height: max(44, cell * calendarScale))
            }
        }
    }

    @ViewBuilder
    private func day(_ date: Date) -> some View {
        let count = counts[date, default: 0]
        let selected = selectedDay == date
        let isToday = calendar.isDate(date, inSameDayAs: today)
        let label = Text(date.formatted(.dateTime.day()))
            .font(.system(size: cell * 0.50, weight: count > 0 ? .bold : date > today ? .regular : .medium))
            .tracking(-1)
            .foregroundStyle(isToday ? Color.black : selected ? amber : count > 0 ? .orange : .black)
            .frame(width: cell, height: cell)
            .background {
                if count > 0 {
                    stamp
                }
                if isToday {
                    Circle().fill(amber).scaleEffect(0.73)
                }
            }
            .overlay {
                if selected {
                    Circle().strokeBorder(amber, lineWidth: 2)
                }
            }
            .scaleEffect(calendarScale)
            .frame(maxWidth: .infinity)
            .frame(height: max(44, cell * calendarScale))
            .contentShape(Rectangle())
        let name = date.formatted(.dateTime.weekday(.wide).month(.wide).day())
        if count > 0 {
            Button { selectedDay = selected ? nil : date } label: { label }
                .buttonStyle(.plain)
                .accessibilityLabel((isToday ? "Today, " : "") + name)
                .accessibilityValue(CountLabel.string(count, "workout"))
                .accessibilityIdentifier(date == counts.keys.max() ? "historyTrainingDayLatest" : "historyTrainingDay")
                .accessibilityAddTraits(selected ? .isSelected : [])
                .accessibilityHint(selected ? "Shows all workouts" : "Filters workouts to this day")
        } else {
            label.accessibilityLabel((isToday ? "Today, " : "") + name)
        }
    }

    private var stamp: some View {
        Canvas { context, size in
            let radius = size.width / 2
            context.translateBy(x: radius, y: radius)
            context.rotate(by: .degrees(-18))
            var dots = Path()
            for column in -6 ... 6 {
                for row in -6 ... 6 {
                    let x = CGFloat(column) * radius / 6
                    let y = CGFloat(row) * radius / 6
                    let distance = hypot(x, y) / radius
                    guard distance <= 1, distance > 0.64 else { continue }
                    let r = radius * (0.047 + (1 - distance) * 0.19)
                    dots.addEllipse(in: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r))
                }
            }
            context.fill(dots, with: .color(.black))
        }
        .background(Circle().fill(.black).scaleEffect(0.73))
        .frame(width: cell, height: cell)
    }
}

private struct MonthButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold))
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())
            .opacity(enabled ? (configuration.isPressed ? 0.6 : 1) : 0.32)
    }
}

// MARK: - PR tag

/// The lone accent in the history ledger: a small outlined "PR"
/// capsule marking a session or exercise that set a new all-time top
/// weight. Shared by the list rows and the session detail so the
/// signal reads identically in both places.
struct PRTag: View {
    var body: some View {
        Text("PR")
            .font(Typography.micro)
            .foregroundStyle(Tint.primaryText)
            .padding(.horizontal, Space.sm)
            .padding(.vertical, 1)
            .overlay(Capsule().stroke(Tint.primaryDim, lineWidth: 1))
            .accessibilityLabel("Personal record")
    }
}

// MARK: - Superset tag

/// PRTag's sibling for superset membership: the same outlined capsule
/// carrying the chain glyph and the member's "A1"-style position tag,
/// so a linked exercise reads identically on the receipt, the cards,
/// and the history ledger.
struct SupersetTag: View {
    let tag: String

    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: "link")
            Text(tag)
                .monospacedDigit()
        }
        .font(Typography.micro)
        .foregroundStyle(Tint.primaryText)
        .padding(.horizontal, Space.sm)
        .padding(.vertical, 1)
        .overlay(Capsule().stroke(Tint.primaryDim, lineWidth: 1))
        .accessibilityLabel("Superset position \(tag)")
    }
}

// MARK: - Helpers

extension WorkoutSession {
    /// Distinct muscle groups touched by this session, in plan order
    /// (i.e. the order the user worked through them). Used by the
    /// row chrome to derive the workout title and the muscle-dot
    /// strip — and by the session detail screen for the same.
    var distinctMuscleGroupsInOrder: [MuscleGroup] {
        orderedExercises.distinctMuscleGroupsInOrder
    }
}

nonisolated extension [Exercise] {
    /// Distinct muscle groups in array order.
    var distinctMuscleGroupsInOrder: [MuscleGroup] {
        var seen = Set<MuscleGroup>()
        return compactMap { seen.insert($0.group).inserted ? $0.group : nil }
    }
}

nonisolated extension [MuscleGroup] {
    /// A workout's name from the groups it worked, in order: "Chest day",
    /// "Chest + Back", or "Full body" past two.
    var workoutTitle: String {
        switch count {
        case 0: "Workout"
        case 1: "\(self[0].displayName) day"
        case 2: "\(self[0].displayName) + \(self[1].displayName)"
        default: "Full body"
        }
    }
}
