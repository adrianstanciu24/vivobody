//
//  MuscleContributors.swift
//  vivobody
//
//  Ranked muscle and exercise credit uses the same calendar window as
//  the total above, independent of the lifetime training split.
//

import SwiftUI
import VivoKit

struct MuscleContributors: View {
    let muscle: Muscle
    let detail: AnatomyHeatmap.Detail
    let period: AnatomyHeatmap.Period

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
                    EffectiveSetsRow(name: exercise.name, sets: exercise.sets,
                                     share: exercise.sets / detail.sets, period: period)
                        .accessibilityIdentifier("insightsMuscleExercise")
                }
            }
            Text("Effective sets account for effort and the muscle’s role in each exercise.")
                .font(Typography.caption)
                .foregroundStyle(Ink.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// The muscles behind the brightest areas of the figure beside it.
struct MostTrainedMuscles: View {
    let snapshot: AnatomyHeatmap.Snapshot
    let period: AnatomyHeatmap.Period

    private static let limit = 5

    private var ranked: [(muscle: Muscle, sets: Double)] {
        snapshot.muscles
            .filter { $0.key.isVisualized && $0.value.sets > 0 }
            .map { (muscle: $0.key, sets: $0.value.sets) }
            .sorted { $0.sets == $1.sets ? $0.muscle.displayName < $1.muscle.displayName : $0.sets > $1.sets }
    }

    var body: some View {
        let ranked = ranked
        let top = ranked.first?.sets ?? 1
        VStack(alignment: .leading, spacing: Space.md) {
            Divider()
            SectionHeader(title: "Most trained", trailing: period.label)
            ForEach(ranked.prefix(Self.limit), id: \.muscle) { entry in
                EffectiveSetsRow(name: entry.muscle.displayName, sets: entry.sets,
                                 share: entry.sets / top, period: period)
                    .accessibilityIdentifier("insightsMostTrainedMuscle")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct EffectiveSetsRow: View {
    let name: String
    let sets: Double
    let share: Double
    let period: AnatomyHeatmap.Period
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Space.xs))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: Space.md))
        let sets = InsightsFormat.setsLabel(sets)
        VStack(alignment: .leading, spacing: Space.sm) {
            layout {
                Text(name)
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
                            .frame(width: proxy.size.width * CGFloat(share))
                    }
            }
            .frame(height: 3)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name)
        .accessibilityValue("\(sets) effective sets in \(period.label)")
    }
}
