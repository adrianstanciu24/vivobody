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
            VStack(alignment: .leading, spacing: Space.lg) {
                NavigationLink { destination } label: { heading }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(presentation.templateName), \(presentation.metadata)")
                    .accessibilityHint("Opens this workout template")
                    .accessibilityIdentifier("todayUpNextPreview")

                VStack(spacing: 0) {
                    ForEach(Array(preview.rows.enumerated()), id: \.element.id) { index, row in
                        if index > 0 {
                            hairline
                        }
                        TodayUpNextExerciseRow(number: index + 1, row: row, usesAccessibilityLayout: usesAccessibilityLayout)
                            .padding(.vertical, Space.md)
                    }
                    if preview.remainingCount > 0 {
                        hairline
                        moreRow(count: preview.remainingCount)
                    }
                }

                hairline
                lastTime
            }
        }
    }

    private var hairline: some View {
        Rectangle()
            .fill(Surface.edge)
            .frame(height: 0.5)
            .accessibilityHidden(true)
    }

    @ScaledMetric(relativeTo: .largeTitle) private var titleSize: CGFloat = 38

    private var heading: some View {
        HStack(spacing: Space.md) {
            VStack(alignment: .leading, spacing: Space.sm) {
                Text(presentation.templateName)
                    .font(.system(size: titleSize, weight: .regular))
                    .tracking(-1)
                    .foregroundStyle(Ink.primary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(presentation.metadata)
                    .instrumentCaption()
                    .fixedSize(horizontal: false, vertical: true)
            }
            .shadow(color: Surface.instrument, radius: 3)
            Spacer(minLength: 0)
            Image(systemName: "arrow.up.right")
                .font(.headline)
                .foregroundStyle(Ink.primary)
                .frame(width: 34, height: 34)
                .background(Surface.instrument, in: Circle())
                .overlay { Circle().strokeBorder(Ink.tertiary.opacity(0.5), lineWidth: 0.7) }
                .accessibilityHidden(true)
        }
        .frame(maxWidth: .infinity, minHeight: 94, alignment: .leading)
        .background(alignment: .trailing) {
            if !usesAccessibilityLayout {
                JournalFibers().containerRelativeFrame(.horizontal) { width, _ in width * 0.55 }
            }
        }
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
                    valueFont: Typography.statValueCompact,
                    columnWeights: presentation.lastTime.columns.count == 3 ? [3, 3, 4] : nil,
                    journalDigitHeight: 24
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
                            .font(.title2.weight(.medium))
                            .foregroundStyle(Ink.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(Self.caption)
                            .font(Typography.caption)
                            .foregroundStyle(Ink.tertiary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: Space.sm)
                    Image(systemName: "chevron.right")
                        .font(Typography.headline)
                        .foregroundStyle(Ink.tertiary)
                        .accessibilityHidden(true)
                }
                .frame(maxWidth: .infinity, minHeight: Space.tapMin, alignment: .leading)
                .padding(.vertical, Space.md)
                .background(alignment: .trailing) {
                    JournalFibers().frame(width: 136).opacity(0.24)
                }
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

    @ScaledMetric(relativeTo: .headline) private var digitHeight: CGFloat = 20

    var body: some View {
        HStack(spacing: Space.md) {
            Text(String(format: "%02d", number))
                .font(.system(.caption, design: .monospaced, weight: .medium))
                .foregroundStyle(Tint.primaryText)
            VStack(alignment: .leading, spacing: Space.xs) {
                Text(row.groupName)
                    .instrumentCaption()
                Text(row.name)
                    .font(.system(.body, weight: .medium))
                    .tracking(-0.25)
                    .foregroundStyle(Ink.primary)
                    .fixedSize(horizontal: false, vertical: true)
                if usesAccessibilityLayout {
                    Text(row.scheme).foregroundStyle(Ink.secondary)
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

    @ViewBuilder
    private var scheme: some View {
        let parts = row.scheme.components(separatedBy: " × ")
        if parts.count == 2, parts.allSatisfy({ !$0.isEmpty && $0.count <= 3 && $0.allSatisfy(\.isNumber) }) {
            HStack(spacing: 6) {
                InstrumentReadout(value: parts[0], role: .journal, height: digitHeight, limit: 46)
                Text("×").font(.body).foregroundStyle(Ink.tertiary)
                InstrumentReadout(value: parts[1], role: .journal, height: digitHeight, limit: 46)
            }
            .foregroundStyle(Ink.primary)
            .fixedSize()
        } else {
            Text(row.scheme)
                .font(.system(.callout, design: .monospaced))
                .foregroundStyle(Ink.primary)
                .multilineTextAlignment(.trailing)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
