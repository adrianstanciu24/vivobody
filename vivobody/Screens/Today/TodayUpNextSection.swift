//
//  TodayUpNextSection.swift
//  vivobody
//
//  The template heading and overflow link navigate; the pinned action
//  remains the only workout start control.
//

import SwiftUI
import VivoKit

struct TodayUpNextSection<Destination: View>: View {
    let presentation: TodayUpNextPresentation
    let usesAccessibilityLayout: Bool
    private let destination: Destination

    init(
        presentation: TodayUpNextPresentation,
        usesAccessibilityLayout: Bool,
        @ViewBuilder destination: () -> Destination
    ) {
        self.presentation = presentation
        self.usesAccessibilityLayout = usesAccessibilityLayout
        self.destination = destination()
    }

    var body: some View {
        let preview = presentation.preview(accessibilityLayout: usesAccessibilityLayout)
        VStack(alignment: .leading, spacing: Space.lg) {
            JournalHeading(title: "Up next", trailing: presentation.scheduleText)
            NavigationLink { destination } label: { heading }
                .buttonStyle(.plain)
                .accessibilityLabel("\(presentation.templateName), \(presentation.metadata)")
                .accessibilityHint("Opens this workout template")
                .accessibilityIdentifier("todayUpNextPreview")

            VStack(spacing: 0) {
                ForEach(Array(preview.rows.enumerated()), id: \.element.id) { index, row in
                    hairline
                    TodayUpNextExerciseRow(number: index + 1, row: row, usesAccessibilityLayout: usesAccessibilityLayout)
                        .padding(.vertical, Space.md)
                }
                if preview.remainingCount > 0 {
                    hairline
                    moreRow(count: preview.remainingCount)
                }
                hairline
            }
            lastTime
        }
    }

    private var hairline: some View {
        Rectangle()
            .fill(Surface.edge)
            .frame(height: 0.5)
            .accessibilityHidden(true)
    }

    private var heading: some View {
        VStack(alignment: .leading, spacing: Space.sm) {
            HStack(alignment: .firstTextBaseline, spacing: Space.sm) {
                Text(presentation.templateName)
                    .font(.system(.largeTitle, design: .rounded, weight: .semibold))
                    .tracking(-1.2)
                    .foregroundStyle(Ink.studio)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Image(systemName: "arrow.up.right")
                    .font(.title2.weight(.medium))
                    .foregroundStyle(Tint.primaryText)
                    .accessibilityHidden(true)
            }
            Text(presentation.metadata)
                .instrumentCaption()
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, minHeight: Space.tapMin, alignment: .leading)
        .contentShape(Rectangle())
    }

    private func moreRow(count: Int) -> some View {
        NavigationLink { destination } label: {
            HStack(spacing: Space.md) {
                Text("+\(count) more")
                    .font(Typography.body)
                    .foregroundStyle(Ink.secondary)
                Spacer(minLength: Space.sm)
                Image(systemName: "chevron.right")
                    .font(Typography.caption)
                    .foregroundStyle(Ink.quaternary)
                    .accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity, minHeight: Space.tapMin, alignment: .leading)
            .padding(.vertical, Space.xs)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(count) more exercises")
        .accessibilityHint("Opens this workout template")
    }

    private var lastTime: some View {
        VStack(alignment: .leading, spacing: Space.md) {
            Text(presentation.lastTime.title)
                .instrumentCaption()
                .fixedSize(horizontal: false, vertical: true)
            if !presentation.lastTime.columns.isEmpty {
                StatStrip(
                    stats: presentation.lastTime.columns.map { column in
                        Stat(
                            value: column.value,
                            unit: column.unit,
                            label: column.label,
                            accessibilityLabel: column.accessibilityLabel
                        )
                    },
                    valueFont: .system(.title2, design: .rounded, weight: .semibold),
                    columnWeights: presentation.lastTime.columns.count == 3 ? [2, 3, 5] : nil,
                    edgeAligned: true
                )
                .padding(.top, Space.xs)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(presentation.lastTime.accessibilityLabel)
        .accessibilityIdentifier("todayUpNextLastTime")
    }
}

/// Holds the Up next slot open when no saved template qualifies for a preview.
/// It only opens Library, where templates are scheduled; the pinned bar stays
/// the only way to start.
struct TodayUpNextPlaceholder: View {
    private static let caption = "Schedule a template in Library to see it here."

    let onOpenLibrary: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Space.lg) {
            JournalHeading(title: "Up next", trailing: "None scheduled")
            Button(action: onOpenLibrary) {
                HStack(alignment: .center, spacing: Space.md) {
                    VStack(alignment: .leading, spacing: Space.sm) {
                        Text("No workout planned")
                            .font(.system(.title, design: .rounded, weight: .semibold))
                            .tracking(-0.8)
                            .foregroundStyle(Ink.studio)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(Self.caption)
                            .font(.subheadline)
                            .foregroundStyle(Ink.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: Space.sm)
                    Image(systemName: "arrow.up.right")
                        .font(.title2.weight(.medium))
                        .foregroundStyle(Tint.primaryText)
                        .accessibilityHidden(true)
                }
                .frame(maxWidth: .infinity, minHeight: Space.tapMin, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Up next. No workout planned. \(Self.caption)")
            .accessibilityHint("Opens Library")
            .accessibilityIdentifier("todayUpNextPlaceholder")
        }
    }
}

private struct TodayUpNextExerciseRow: View {
    let number: Int
    let row: TodayUpNextPresentation.ExerciseRow
    let usesAccessibilityLayout: Bool

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Space.md) {
            Text(String(format: "%02d", number))
                .font(.system(.caption, design: .monospaced, weight: .medium))
                .foregroundStyle(Tint.primaryText)
            VStack(alignment: .leading, spacing: Space.xs) {
                Text(row.name)
                    .font(.system(.body, weight: .semibold))
                    .tracking(-0.25)
                    .foregroundStyle(Ink.studio)
                    .fixedSize(horizontal: false, vertical: true)
                Text(row.groupName)
                    .instrumentCaption()
                    .fixedSize(horizontal: false, vertical: true)
                if usesAccessibilityLayout {
                    scheme
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if !usesAccessibilityLayout {
                scheme
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(row.accessibilityLabel)
    }

    private var scheme: some View {
        Text(row.scheme)
            .font(.system(.headline, design: .rounded))
            .monospacedDigit()
            .foregroundStyle(Ink.studio)
            .multilineTextAlignment(usesAccessibilityLayout ? .leading : .trailing)
            .fixedSize(horizontal: false, vertical: true)
    }
}
