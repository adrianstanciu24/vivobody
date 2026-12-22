//
//  ExerciseComparisonMusclePanel.swift
//  vivobody
//
import SwiftUI
import VivoKit

extension ExerciseComparisonScreen {
    // MARK: - Muscle panel

    @ViewBuilder
    var musclesPanel: some View {
        let deltas = displayedMuscleDeltas
        if comparison.muscleDeltas.isEmpty {
            emptyMusclePanel
        } else {
            VStack(alignment: .leading, spacing: Space.xl) {
                scopeSelector
                if deltas.isEmpty {
                    noVolumeGaugeState
                } else {
                    let changed = deltas.filter { differs($0) }
                    let shared = deltas.filter { !differs($0) }
                    VStack(alignment: .leading, spacing: Space.xs) {
                        Text(summary(count: changed.count))
                            .font(Typography.display)
                            .tracking(-1.2)
                            .foregroundStyle(Ink.studio)
                            .accessibilityAddTraits(.isHeader)
                            .accessibilityIdentifier("comparison-muscles")
                        if muscleScope == .trainingVolume {
                            Text(volumeNote)
                                .font(Typography.sectionHeading)
                                .foregroundStyle(Ink.secondary)
                                .accessibilityLabel("Training volume, \(volumeAvailabilityAccessibilityLabel)")
                                .accessibilityIdentifier("comparison-stimulus")
                        }
                    }
                    muscleRows(changed)
                    if !changed.isEmpty, !shared.isEmpty {
                        Text("Same in both").panelLegend()
                    }
                    muscleRows(shared)
                }
            }
        }
    }

    private func differs(_ delta: ExerciseComparison.MuscleDelta) -> Bool {
        switch muscleScope {
        case .trainingVolume: delta.anchorVolumeCredit != delta.otherVolumeCredit
        case .allInvolvement: delta.anchorRole != delta.otherRole
        }
    }

    private func summary(count: Int) -> String {
        if count == 0 {
            return muscleScope == .trainingVolume ? "Same volume credit" : "Same muscle roles"
        }
        return count == 1 ? "1 muscle differs" : "\(count) muscles differ"
    }

    private var volumeNote: String {
        switch comparison.trainingVolumeAvailability {
        case .both: "Volume credit per hard set for each muscle."
        case .anchorOnly: "Only A counts toward training volume."
        case .otherOnly: "Only B counts toward training volume."
        case .neither: "Neither counts toward training volume."
        }
    }

    @ViewBuilder
    private func muscleRows(_ rows: [ExerciseComparison.MuscleDelta]) -> some View {
        if !rows.isEmpty {
            VStack(spacing: Space.lg) {
                ForEach(rows, id: \.muscle) { delta in
                    MuscleComparisonGauge(
                        delta: delta,
                        scope: muscleScope,
                        anchorName: anchor.name,
                        otherName: other.name,
                        anchorColor: comparisonLabelColor(.accent),
                        otherColor: comparisonLabelColor(.compare)
                    )
                }
            }
        }
    }

    private var noVolumeGaugeState: some View {
        VStack(alignment: .leading, spacing: Space.md) {
            Text("Neither exercise earns volume credit")
                .font(Typography.title)
                .foregroundStyle(Ink.primary)

            Button("Show anatomical roles") {
                Haptics.selection()
                muscleScope = .allInvolvement
            }
            .font(Typography.sectionHeading)
            .foregroundStyle(Tint.primaryText)
            .frame(minHeight: Space.tapMin)
        }
        .padding(Space.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentCard()
    }

    private var displayedMuscleDeltas: [ExerciseComparison.MuscleDelta] {
        switch muscleScope {
        case .trainingVolume:
            comparison.muscleDeltas.filter {
                $0.anchorVolumeCredit > 0 || $0.otherVolumeCredit > 0
            }
        case .allInvolvement:
            comparison.muscleDeltas
        }
    }

    private var scopeSelector: some View {
        HStack(spacing: 1) {
            choiceButton(label: "Volume credit", selected: muscleScope == .trainingVolume) {
                muscleScope = .trainingVolume
            }
            .accessibilityLabel("Training volume")
            .accessibilityIdentifier("comparison-muscle-scope-volume")
            choiceButton(label: "All roles", selected: muscleScope == .allInvolvement) {
                muscleScope = .allInvolvement
            }
            .accessibilityLabel("All involvement")
            .accessibilityIdentifier("comparison-muscle-scope-all")
        }
    }

    private var emptyMusclePanel: some View {
        VStack(spacing: Space.md) {
            Text("No muscle data")
                .font(Typography.title)
                .foregroundStyle(Ink.primary)
        }
        .frame(maxWidth: .infinity, minHeight: 260)
        .accessibilityIdentifier("comparison-muscles")
    }

    // MARK: - Volume status

    private var volumeAvailabilityAccessibilityLabel: String {
        switch comparison.trainingVolumeAvailability {
        case .both:
            "Both \(anchor.name) and \(other.name) can earn hard-set volume"
        case .anchorOnly:
            "\(anchor.name) can earn hard-set volume; \(other.name) cannot"
        case .otherOnly:
            "\(other.name) can earn hard-set volume; \(anchor.name) cannot"
        case .neither:
            "Neither \(anchor.name) nor \(other.name) can earn hard-set volume"
        }
    }
}

// MARK: - Mirrored muscle gauge

private struct MuscleComparisonGauge: View {
    let delta: ExerciseComparison.MuscleDelta
    let scope: ExerciseComparison.AnatomyScope
    let anchorName: String
    let otherName: String
    let anchorColor: Color
    let otherColor: Color

    var body: some View {
        VStack(spacing: Space.sm) {
            ViewThatFits(in: .horizontal) {
                ZStack {
                    roles
                    Text(delta.muscle.displayName)
                        .font(Typography.headline)
                        .fixedSize()
                        .padding(.horizontal, roleInset)
                }
                VStack(spacing: Space.xs) {
                    Text(delta.muscle.displayName).font(Typography.headline)
                    roles
                }
            }
            HStack(spacing: Space.xs) {
                SegmentLadder(fraction: anchorStrength, segments: 20, tint: anchorColor, height: 12)
                    .scaleEffect(x: -1, y: 1)
                SegmentLadder(fraction: otherStrength, segments: 20, tint: otherColor, height: 12)
            }
        }
        .foregroundStyle(Ink.studio)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    @ScaledMetric(relativeTo: .footnote) private var roleWidth: CGFloat = 94
    private var roleInset: CGFloat {
        scope == .trainingVolume ? roleWidth * 0.72 : roleWidth
    }

    private var roles: some View {
        HStack {
            Text(roleLabel(role: delta.anchorRole, strength: anchorStrength))
                .foregroundStyle(anchorColor)
            Spacer()
            Text(roleLabel(role: delta.otherRole, strength: otherStrength))
                .foregroundStyle(otherColor)
        }
        .font(Typography.metricUnit)
        .textCase(.uppercase)
    }

    private var anchorStrength: Double {
        strength(role: delta.anchorRole, volumeCredit: delta.anchorVolumeCredit)
    }

    private var otherStrength: Double {
        strength(role: delta.otherRole, volumeCredit: delta.otherVolumeCredit)
    }

    private func strength(role: MuscleRole?, volumeCredit: Double) -> Double {
        switch scope {
        case .trainingVolume: volumeCredit
        case .allInvolvement: role?.anatomyIntensity ?? 0
        }
    }

    private func roleLabel(role: MuscleRole?, strength: Double) -> String {
        switch scope {
        case .trainingVolume:
            strength.formatted(.percent)
        case .allInvolvement:
            role?.displayName ?? "—"
        }
    }

    private func roleDescription(role: MuscleRole?, strength: Double) -> String {
        switch scope {
        case .trainingVolume:
            if strength >= 0.999 {
                return "full training-volume credit"
            }
            if strength > 0 {
                return "\(strength.formatted(.percent)) training-volume credit"
            }
            return "no training-volume credit"
        case .allInvolvement:
            return role.map { "\($0.displayName) role" } ?? "not involved"
        }
    }

    private var accessibilityText: String {
        "\(delta.muscle.displayName). \(anchorName): "
            + roleDescription(role: delta.anchorRole, strength: anchorStrength)
            + ". \(otherName): "
            + roleDescription(role: delta.otherRole, strength: otherStrength)
            + "."
    }
}
