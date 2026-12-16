import SwiftUI
import VivoKit

struct TodayWeekSection: View {
    let today: Date
    let workouts: [Date: Int]
    let scheduledWeekdays: Set<Int>

    @Environment(\.calendar) private var calendar

    var body: some View {
        if let start = calendar.dateInterval(of: .weekOfYear, for: today)?.start {
            let days = (0 ..< 7).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
            VStack(alignment: .leading, spacing: Space.md) {
                JournalHeading(title: "This week", trailing: nil)
                NavigationLink {
                    ConsistencyScreen()
                } label: {
                    HStack(spacing: 0) {
                        ForEach(days, id: \.self) { day in
                            dayColumn(day)
                        }
                    }
                    .frame(minHeight: Space.tapMin)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("todayConsistencyOverview")
                .accessibilityLabel("This week")
                .accessibilityValue(days.map(dayDescription).joined(separator: ", "))
                .accessibilityHint("Opens your consistency calendar")
            }
        }
    }

    private func planned(_ day: Date) -> Bool {
        day >= today && scheduledWeekdays.contains(calendar.component(.weekday, from: day))
    }

    private func dayDescription(_ day: Date) -> String {
        let name = day == today ? "Today" : day.formatted(.dateTime.weekday(.wide))
        if let count = workouts[day] {
            return count == 1 ? "\(name) trained" : "\(name) trained \(count) times"
        }
        if planned(day) { return "\(name) scheduled" }
        return name
    }

    private func dayColumn(_ day: Date) -> some View {
        VStack(spacing: Space.sm) {
            Text(WeekdayLabels.veryShort(calendar.component(.weekday, from: day), calendar))
                .font(.system(.caption, design: .monospaced, weight: .medium))
                .foregroundStyle(day == today ? Tint.primaryText : Ink.secondary)
            ZStack {
                if day == today {
                    Circle().strokeBorder(Tint.primaryText, lineWidth: 1.5)
                }
                if workouts[day] != nil {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 20))
                        .foregroundStyle(Tint.primaryText)
                } else if planned(day) {
                    Circle().strokeBorder(Ink.studio, lineWidth: 1.5).frame(width: 12, height: 12)
                } else {
                    Circle().fill(Ink.tertiary).frame(width: 5, height: 5)
                }
            }
            .frame(width: 32, height: 32)
        }
        .frame(maxWidth: .infinity)
    }
}
