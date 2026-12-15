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
    let detail: AnatomyTimeline.Detail
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: Space.md) {
            Divider()
            SectionHeader(title: "Top exercises", trailing: "14 days")
            if detail.exercises.isEmpty {
                Text(detail.daysSinceTraining == nil
                    ? "No working sets logged for \(muscle.displayName) through this date."
                    : "No working sets for \(muscle.displayName) in these 14 days.")
                    .font(Typography.body)
                    .foregroundStyle(Ink.secondary)
                    .accessibilityIdentifier("insightsMuscleEmpty")
            } else {
                ForEach(detail.exercises) { exercise in
                    row(exercise)
                }
            }
            Text("Effective sets account for effort and the muscle’s role in each exercise. Development reflects sustained training, not measured muscle growth.")
                .font(Typography.caption)
                .foregroundStyle(Ink.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func row(_ exercise: AnatomyTimeline.Contribution) -> some View {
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
                            .frame(width: proxy.size.width * CGFloat(exercise.sets / detail.fortnightSets))
                    }
            }
            .frame(height: 3)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(exercise.name)
        .accessibilityValue("\(sets) effective sets in 14 days")
        .accessibilityIdentifier("insightsMuscleExercise")
    }
}
