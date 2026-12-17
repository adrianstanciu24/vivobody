//
//  MuscleContributors.swift
//  vivobody
//
//  Ranked exercise credit uses the same muscle and calendar window
//  as the total above, independent of the lifetime training split.
//

import SwiftUI
import VivoKit

struct MuscleContributors: View {
    let muscle: Muscle
    let detail: AnatomyHeatmap.Detail
    let period: AnatomyHeatmap.Period
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: Space.md) {
            Divider()
            SectionHeader(title: "Top exercises", trailing: period.label)
            if detail.exercises.isEmpty {
                Text("No working sets for \(muscle.displayName) in the last \(period.label).")
                    .font(Typography.body)
                    .foregroundStyle(Ink.secondary)
                    .accessibilityIdentifier("insightsMuscleEmpty")
            } else {
                ForEach(detail.exercises) { exercise in
                    row(exercise)
                }
            }
            Text("Effective sets account for effort and the muscle’s role in each exercise.")
                .font(Typography.caption)
                .foregroundStyle(Ink.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func row(_ exercise: AnatomyHeatmap.Contribution) -> some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Space.xs))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: Space.md))
        let sets = InsightsFormat.setsLabel(exercise.sets)
        return VStack(alignment: .leading, spacing: Space.sm) {
            layout {
                Text(exercise.name)
                    .font(.system(.body, design: .rounded, weight: .medium))
                    .foregroundStyle(Ink.training)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text("\(sets) sets")
                    .font(.system(.subheadline, design: .monospaced))
                    .foregroundStyle(Ink.secondary)
                    .fixedSize(horizontal: true, vertical: false)
            }
            GeometryReader { proxy in
                Rectangle().fill(Surface.cardTint)
                    .overlay(alignment: .leading) {
                        Rectangle().fill(Tint.primary)
                            .frame(width: proxy.size.width * CGFloat(exercise.sets / detail.sets))
                    }
            }
            .frame(height: 3)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(exercise.name)
        .accessibilityValue("\(sets) effective sets in \(period.label)")
        .accessibilityIdentifier("insightsMuscleExercise")
    }
}
