//
//  MonthWidget.swift
//  vivobody
//
//  This month as a printed calendar, one halftone stamp per training day.
//

import SwiftUI
import VivoKit
import WidgetKit

struct MonthWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetShared.consistencyKind, provider: SnapshotProvider(key: WidgetShared.consistencySnapshotKey, galleryPlaceholder: ConsistencySnapshot.placeholder, empty: ConsistencySnapshot.empty, refreshInterval: 86400)) { entry in
            MonthView(snapshot: entry.snapshot, date: entry.date)
                .widgetURL(URL(string: "vivobody://history"))
        }
        .configurationDisplayName("Training Month")
        .description("A stamp for every day you trained this month.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular, .accessoryInline])
        .contentMarginsDisabled()
    }
}

struct MonthView: View {
    let snapshot: ConsistencySnapshot
    let date: Date
    @Environment(\.widgetFamily) private var family

    private var days: [ConsistencyDaySnapshot] {
        snapshot.weeks.flatMap(\.self).filter { $0.level > 0 }
    }

    private var trained: Set<Int> {
        let calendar = Calendar.current
        return Set(days.filter { calendar.isDate($0.date, equalTo: date, toGranularity: .month) }.map { calendar.component(.day, from: $0.date) })
    }

    private var monthName: String {
        date.formatted(.dateTime.month(.wide))
    }

    /// The stored streak stands until a whole week passes without a workout.
    private var streak: Int {
        let calendar = Calendar.current
        guard let week = calendar.dateInterval(of: .weekOfYear, for: date)?.start,
              let last = calendar.date(byAdding: .weekOfYear, value: -1, to: week) else { return 0 }
        return days.contains { $0.date >= last && $0.date <= date } ? snapshot.weekStreak : 0
    }

    var body: some View {
        let trained = trained
        let spoken = String(localized: "\(monthName): \(trained.count) training days")
        switch family {
        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                VStack(spacing: -1) {
                    Text("\(streak)").font(.system(size: 26, weight: .bold)).tracking(-1)
                    Text("weeks").font(.system(size: 12, weight: .medium))
                }
            }
            .containerBackground(for: .widget) { Color.clear }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(streak)-week training streak")
        case .accessoryInline:
            Text("\(streak)-week training streak")
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 0) {
                Text("\(trained.count)").font(.system(size: 30, weight: .bold)).tracking(-1.6).widgetAccentable()
                Text("training days in \(monthName)").font(.system(size: 14, weight: .medium)).minimumScaleFactor(0.7)
            }
            .lineLimit(1)
            .frame(maxWidth: .infinity, alignment: .leading)
            .containerBackground(for: .widget) { Color.clear }
            .accessibilityElement(children: .combine)
        case .systemMedium:
            WidgetPlate(design: .mediumPlate) { plate in
                ZStack(alignment: .topLeading) {
                    MonthCalendar(trained: trained, date: date, plate: plate, numbered: true,
                                  origin: CGPoint(x: plate.size.width - 196, y: 28), step: CGSize(width: 29, height: 28), radius: 14.5)
                    Text(monthName).font(.system(size: 11 * plate.type, weight: .bold, design: .monospaced)).tracking(0.5).textCase(.uppercase)
                        .frame(maxWidth: 130, alignment: .leading)
                        .pinned(.topLeading, y: 16)
                    PressType(text: "\(trained.count)", size: 112, width: 132, origin: CGPoint(x: 9, y: plate.size.height - 47))
                        .widgetAccentable()
                    Text(trained.count == 1 ? "training day" : "training days")
                        .font(plate.label(14, .semibold)).tracking(-0.3)
                        .frame(maxWidth: 130, alignment: .leading)
                        .pinned(.bottomLeading, y: 15)
                }
                .foregroundStyle(plate.ink)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(spoken)
            } background: {
                HistoryPrintBackground()
            }
        default:
            WidgetPlate(design: .smallPlate) { plate in
                ZStack(alignment: .topLeading) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(monthName.uppercased())
                        Spacer(minLength: 6)
                        Text("\(trained.count)").widgetAccentable()
                    }
                    .font(plate.label(17, .bold)).tracking(-0.75)
                    .pinned(.topLeading)
                    MonthCalendar(trained: trained, date: date, plate: plate, numbered: false,
                                  origin: CGPoint(x: 22, y: 56), step: CGSize(width: 21, height: 22.5), radius: 11.4)
                }
                .foregroundStyle(plate.ink)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(spoken)
            } background: {
                HistoryPrintBackground()
            }
        }
    }
}

private struct MonthCalendar: View {
    let trained: Set<Int>
    let date: Date
    let plate: PlateContext
    let numbered: Bool
    let origin: CGPoint
    let step: CGSize
    let radius: CGFloat

    private static let today = Color(red: 1, green: 0.816, blue: 0.29)

    var body: some View {
        let calendar = Calendar.current
        let first = calendar.dateInterval(of: .month, for: date)?.start ?? date
        let lead = (calendar.component(.weekday, from: first) - calendar.firstWeekday + 7) % 7
        let count = calendar.range(of: .day, in: .month, for: date)?.count ?? 31
        let today = calendar.component(.day, from: date)
        let rows = (lead + count + 6) / 7
        let fit = rows > 5 ? CGFloat(4) / CGFloat(rows - 1) : 1
        let radius = radius * (rows > 5 ? 0.9 : 1)
        Canvas { context, _ in
            for day in 1 ... count {
                let slot = lead + day - 1
                let center = CGPoint(x: origin.x + CGFloat(slot % 7) * step.width, y: origin.y + CGFloat(slot / 7) * step.height * fit)
                let stamped = trained.contains(day)
                let core = Path(ellipseIn: CGRect(x: center.x - radius * CalendarDayStamp.core, y: center.y - radius * CalendarDayStamp.core,
                                                  width: radius * 2 * CalendarDayStamp.core, height: radius * 2 * CalendarDayStamp.core))
                if stamped {
                    context.fill(CalendarDayStamp.halftone(center: center, radius: radius), with: .color(plate.ink))
                }
                if stamped || day == today {
                    context.fill(core, with: .color(day == today ? Self.today : plate.ink))
                }
                if numbered {
                    let marked = stamped || day == today
                    // Without the amber sheet the number is cut out of its stamp.
                    var layer = context
                    if marked, !(plate.printed && day == today) {
                        layer.blendMode = .destinationOut
                    }
                    layer.draw(Text("\(day)").font(.system(size: rows > 5 ? 10.5 : 11.5, weight: .semibold))
                        .foregroundStyle(plate.ink), at: center)
                } else if !stamped, day != today {
                    context.fill(Path(ellipseIn: CGRect(x: center.x - 1.5, y: center.y - 1.5, width: 3, height: 3)), with: .color(plate.ink))
                }
            }
        }
        .widgetAccentable()
    }
}
