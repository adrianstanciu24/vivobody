//
//  UpNextWidget.swift
//  vivobodyWidgets
//
//  The "Up Next" widget — small family only. Shows today's scheduled
//  workout as a compact card, with a separate start/resume action,
//  or the next rest-day target. The surrounding tile opens Today.
//

import AppIntents
import SwiftUI
import VivoKit
import WidgetKit

struct UpNextWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(
            kind: WidgetShared.upNextKind,
            provider: SnapshotProvider(
                key: WidgetShared.upNextSnapshotKey,
                galleryPlaceholder: UpNextSnapshot.placeholder,
                empty: UpNextSnapshot.empty,
                refreshInterval: 30 * 60
            )
        ) { entry in
            UpNextWidgetView(snapshot: entry.snapshot)
        }
        .configurationDisplayName("Up Next")
        .description("Today's scheduled workout or the next rest-day target.")
        .supportedFamilies([.systemSmall])
        .contentMarginsDisabled()
    }
}

struct UpNextWidgetView: View {
    @Environment(\.widgetRenderingMode) private var mode
    @Environment(\.showsWidgetContainerBackground) private var hasBackground
    let snapshot: UpNextSnapshot

    private var printed: Bool {
        mode == .fullColor && hasBackground
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            WidgetCardHeader(title: "Up next", timeframe: "Today")
            Text(title.uppercased())
                .font(.system(size: 36, weight: .bold))
                .tracking(-1.4)
                .lineLimit(2)
                .minimumScaleFactor(0.48)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .accessibilityLabel(title)
            if snapshot.kind == .scheduled {
                scheduledFooter
            } else {
                Text(subtitle)
                    .font(.caption.monospaced().bold())
                    .lineLimit(3)
                    .minimumScaleFactor(0.8)
            }
        }
        .foregroundStyle(printed ? Color.black : .white)
        .padding(15)
        .widgetURL(URL(string: "vivobody://today"))
        .widgetBackground(print: true)
    }

    private var scheduledFooter: some View {
        HStack(spacing: Space.xs) {
            VStack(alignment: .leading, spacing: 0) {
                Text(snapshot.totalSets, format: .number)
                    .font(.system(size: 26, weight: .bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.65)
                Text(snapshot.totalSets == 1 ? "set" : "sets").notation()
            }.accessibilityElement(children: .ignore)
                .accessibilityLabel("\(snapshot.totalSets) planned \(snapshot.totalSets == 1 ? "set" : "sets")")
            Spacer(minLength: 0)
            Button(intent: StartTodaysWorkoutIntent()) {
                Image(systemName: "arrow.up.right")
                    .font(Typography.headline)
                    .foregroundStyle(printed ? Tint.primary : Color.white)
                    .frame(width: Space.tapMin, height: Space.tapMin)
                    .background(printed ? Color.black : .white.opacity(0.2))
            }
            .buttonStyle(.plain)
            .widgetAccentable()
            .accessibilityLabel("Start \(title)")
            .accessibilityHint("Opens your workout in Vivobody. Resumes a workout if one is already active.")
            .accessibilityIdentifier("upNextWidgetStartButton")
        }
    }

    private var title: String {
        switch snapshot.kind {
        case .scheduled:
            snapshot.templateName ?? "Workout"
        case .rest:
            "Rest"
        case .unscheduled:
            "Start fresh"
        }
    }

    private var subtitle: String {
        switch snapshot.kind {
        case .scheduled:
            return "\(snapshot.totalSets) \(snapshot.totalSets == 1 ? "set" : "sets")"
        case .rest:
            let next = snapshot.nextTemplateName ?? "workout"
            return "Next: \(next) \(dayLabel(snapshot.daysUntil))"
        case .unscheduled:
            return "No schedule"
        }
    }

    private func dayLabel(_ days: Int) -> String {
        switch days {
        case 1: "tomorrow"
        case 2 ... 6: "in \(days)d"
        default: "next week"
        }
    }
}
