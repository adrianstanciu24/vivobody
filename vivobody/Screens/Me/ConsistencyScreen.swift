//  ConsistencyScreen.swift
//  The archive is newest first, so Today returns to the week totals above the current month.

import SwiftUI
import VivoKit

struct ConsistencyScreen: View {
    @Environment(\.sessionAnalytics) private var sessionAnalytics
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.calendar) private var calendar

    var body: some View {
        let history = sessionAnalytics?.consistencyHistory
            ?? ConsistencyHistory.make(dates: [], now: Date(), calendar: calendar)
        let loading = sessionAnalytics?.hasCoreReports == false
        let streak = sessionAnalytics?.overview.streak ?? .none

        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 0) {
                    header(loading ? nil : streak)
                        .id("consistencyTop")
                    ForEach(history.monthStartsNewestFirst, id: \.self) { month in
                        let current = month == history.monthStartsNewestFirst.first
                        StreakCalendar(
                            workoutDays: history.workoutDays,
                            monthWorkoutCount: history.workoutDayCountByMonth[month] ?? 0,
                            month: month,
                            loading: loading,
                            printed: current
                        )
                        .padding(.vertical, Space.lg)
                        .frame(maxWidth: .infinity)
                        .background {
                            if current {
                                HistoryPrintBackground()
                            }
                        }
                    }
                }
                .padding(.bottom, Space.section)
            }
            .scrollBounceBehavior(.basedOnSize, axes: .vertical)
            .background(Surface.instrument.ignoresSafeArea())
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        Haptics.soft()
                        withAnimation(reduceMotion ? nil : .spring(response: 0.4, dampingFraction: 0.85)) {
                            proxy.scrollTo("consistencyTop", anchor: .top)
                        }
                    } label: {
                        Text("Today")
                            .font(Typography.sectionLabel)
                            .frame(minHeight: Space.tapMin)
                    }
                    .accessibilityIdentifier("consistencyToday")
                    .accessibilityHint("Scrolls back to the current month")
                }
            }
        }
    }

    private func header(_ streak: WorkoutStreak?) -> some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Space.md))
            : AnyLayout(HStackLayout(spacing: Space.gutter))
        return VStack(alignment: .leading, spacing: Space.md) {
            Text("CONSISTENCY")
                .font(.system(size: 84, weight: .bold))
                .tracking(-3.5)
                .lineLimit(1)
                .minimumScaleFactor(0.3)
                .foregroundStyle(Ink.studio)
                .accessibilityLabel("Consistency")
                .accessibilityAddTraits(.isHeader)
            Divider()
            layout {
                reading(streak?.current, label: "Current", ink: Tint.primaryText)
                if !typeSize.isAccessibilitySize {
                    Divider().frame(height: 54)
                }
                reading(streak?.longest, label: "Longest", ink: Ink.studio)
            }
            .accessibilityHidden(streak == nil)
            if streak == nil {
                InstrumentLoading(label: "Reading history")
            }
        }
        .frame(maxWidth: 480)
        .padding(.horizontal, Space.gutter)
        .padding(.bottom, Space.xl)
    }

    private func reading(_ weeks: Int?, label: String, ink: Color) -> some View {
        let unit = weeks == 1 ? "week" : "weeks"
        return VStack(alignment: .leading, spacing: 0) {
            Text(weeks.map(String.init) ?? "—")
                .font(.system(size: 58, weight: .semibold))
                .monospacedDigit()
                .tracking(-2.5)
                .foregroundStyle(ink)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text("\(label) · \(unit)".uppercased())
                .font(.caption.monospaced())
                .tracking(1)
                .foregroundStyle(Ink.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label) streak, \(weeks ?? 0) \(unit)")
    }
}

#Preview {
    NavigationStack {
        ConsistencyScreen()
    }
    .preferredColorScheme(.dark)
}
