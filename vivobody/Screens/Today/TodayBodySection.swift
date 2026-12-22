//
//  TodayBodySection.swift
//  vivobody
//
//  The masthead shares the figure's canvas. The transparent scene, not a
//  cutout or a second render, occludes the lettering as the figure turns.
//

import SwiftUI
import VivoKit

struct TodayBodySection: View {
    let height: CGFloat
    let visible: Bool
    let workout: TodayBodyWorkout

    @Environment(\.displayScale) private var displayScale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var expanded = false
    @State private var selection: UUID?

    var body: some View {
        VStack(spacing: Space.sm) {
            hero
            if expanded {
                exercises
            }
        }
        .onChange(of: workout.phase) { collapse() }
        .onChange(of: workout.movements.map(\.id)) { collapse() }
        .onChange(of: workout.current) { selection = nil }
    }

    private func collapse() {
        expanded = false
        selection = nil
    }

    private var exercises: some View {
        VStack(spacing: 0) {
            ForEach(workout.movements, id: \.id) { row in
                Divider()
                let selected = selection == row.id
                Button {
                    selection = selected ? nil : row.id
                    Haptics.selection()
                } label: {
                    HStack(spacing: Space.sm) {
                        Image(systemName: selected ? "scope" : "figure.strengthtraining.traditional")
                            .frame(width: 24)
                            .foregroundStyle(selected ? Tint.primary : Ink.secondary)
                        Text(row.name)
                            .multilineTextAlignment(.leading)
                            .foregroundStyle(Ink.studio)
                        Spacer(minLength: 0)
                        Text(CountLabel.string(row.sets, "set"))
                            .font(.subheadline)
                            .foregroundStyle(Ink.secondary)
                    }
                    .padding(.vertical, Space.xs)
                    .frame(minHeight: Space.tapMin)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(row.name), \(workout.setLabel(row.sets))")
                .accessibilityAddTraits(selected ? .isSelected : [])
                .accessibilityHint(selected ? "Show all workout muscles" : "Highlight muscles on the body model")
                .accessibilityIdentifier("todayExerciseRow")
            }
        }
    }

    private var hero: some View {
        GeometryReader { proxy in
            let scale = min(proxy.size.width, max(1, height) * 0.89)
            let inset = min(height, scale * 0.13)
            ZStack(alignment: .top) {
                masthead(scale: scale)
                ThermalStage(height: height - inset, visible: visible, workout: workout,
                             selection: selection, expanded: expanded)
                {
                    withAnimation(reduceMotion ? nil : .snappy(duration: 0.25)) {
                        if expanded {
                            collapse()
                        } else {
                            expanded = true
                        }
                    }
                }
                .padding(.top, inset)
                dateStamp(scale: scale)
                    .padding(.top, scale * 0.32)
                    .allowsHitTesting(false)
            }
            .frame(maxWidth: .infinity, alignment: .top)
        }
        .frame(height: height)
        .background {
            GeometryReader { proxy in
                Rectangle()
                    .fill(.white)
                    .colorEffect(ShaderLibrary.graphite(.float2(proxy.size), .float(displayScale)))
            }
            .padding(.top, -140)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
        .padding(.horizontal, -Space.gutter)
    }

    private func masthead(scale: CGFloat) -> some View {
        // Negative tracking on the final glyph clips the rounded tip of the Y.
        var title = AttributedString("TODAY")
        let last = title.characters.index(before: title.endIndex)
        title[..<last].tracking = -scale * 0.017
        return Text(title)
            .font(.system(size: scale * 0.35, weight: .semibold, design: .rounded))
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .frame(maxWidth: .infinity)
            .fixedSize(horizontal: false, vertical: true)
            .frame(height: scale * 0.24)
            .foregroundStyle(Ink.studio)
            .accessibilityLabel("Today")
            .accessibilityAddTraits(.isHeader)
            .padding(.horizontal, Space.gutter)
            .frame(width: scale)
    }

    private func dateStamp(scale: CGFloat) -> some View {
        TimelineView(.everyMinute) { time in
            VStack(alignment: .leading, spacing: 2) {
                Text(time.date, format: .dateTime.weekday(.wide))
                Text(time.date, format: .dateTime.day().month(.abbreviated))
            }
            .font(.system(.caption, design: .monospaced, weight: .medium))
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .textCase(.uppercase)
            .tracking(0.7)
            .foregroundStyle(Ink.studio)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .frame(width: scale * 0.235, alignment: .leading)
            .accessibilityElement(children: .combine)
        }
        .shadow(color: .black.opacity(0.9), radius: 2)
        .padding(.horizontal, Space.gutter)
        .frame(width: scale, alignment: .leading)
    }
}
