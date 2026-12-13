//
//  ActiveRepsInstrument.swift
//  vivobody
//
//  Repetition-based working-set instrument leaves. Resistance
//  semantics arrive as immutable input; model writes and scrub persistence
//  remain in bindings and actions supplied by ActiveExerciseCard.
//

import SwiftUI
import VivoKit

struct ActiveRepsInstrument: View {
    let input: ActiveRepsInstrumentInput
    @Binding var weight: Double
    @Binding var reps: Double
    let onScrubEnded: () -> Void
    let adjustResistance: (AccessibilityAdjustmentDirection) -> Void

    @Environment(\.activeExerciseCardDensity) private var density

    var body: some View {
        switch input.instrument.resistanceStyle {
        case .unloaded:
            unloadedInstrument
        case .bodyweightAdded:
            bodyweightInstrument
        case .enteredLoad:
            enteredLoadInstrument
        }
    }

    private var enteredLoadInstrument: some View {
        VStack(alignment: .leading, spacing: Space.sm) {
            if input.instrument.showsLoadInputLegend {
                Text(input.instrument.loadInputLabel)
                    .panelLegendType()
                    .foregroundStyle(Ink.secondary)
            }
            resistanceAccessibleLoadControl {
                BareScrubber(
                    value: $weight,
                    range: input.instrument.unit.strengthRange,
                    step: input.instrument.weightStep,
                    pointsPerStep: 8,
                    fontSize: density.heroFontSize(input.instrument.loadMode == .nonComparable ? 80 : 99),
                    unit: input.instrument.loadUnit(for: weight),
                    unitFontSize: 18,
                    numberColor: Ink.primary,
                    unitColor: Ink.secondary,
                    formatter: input.instrument.activeLoadFormatter,
                    accessibilityLabel: input.instrument.loadInputLabel,
                    showsScrubHint: input.instrument.isActivePage,
                    performsScrubNudge: input.instrument.isActivePage,
                    fitsWidth: true,
                    tickTone: .deep,
                    hitSlop: 12,
                    showsRail: true,
                    keepsRailVisible: true,
                    railEdge: .leading,
                    cancellationID: input.instrument.scrubCancellationID,
                    readoutRole: .load,
                    typedEntry: .decimal,
                    onScrubEnded: onScrubEnded
                )
            }
            ActiveAssistanceDirectionHint(instrument: input.instrument)

            repsRow
        }
    }

    private var bodyweightInstrument: some View {
        VStack(alignment: .leading, spacing: Space.sm) {
            ActiveBodyweightLoadLegend()

            HStack(alignment: .lastTextBaseline, spacing: Space.sm) {
                Text("BW")
                    .font(Typography.bigMetric)
                    .foregroundStyle(Ink.primary)
                    .monospaced()
                    .accessibilityLabel("Bodyweight")

                Spacer(minLength: Space.lg)

                Text("+")
                    .font(Typography.statValue)
                    .foregroundStyle(Ink.secondary)
                    .accessibilityHidden(true)
                BareScrubber(
                    value: $weight,
                    range: input.instrument.unit.strengthRange,
                    step: input.instrument.weightStep,
                    pointsPerStep: 8,
                    fontSize: 40,
                    unit: input.instrument.unit.symbol,
                    unitFontSize: 13,
                    numberColor: Ink.secondary,
                    unitColor: Ink.secondary,
                    accessibilityLabel: input.instrument.loadInputLabel,
                    showsScrubHint: input.instrument.isActivePage,
                    performsScrubNudge: input.instrument.isActivePage,
                    fitsWidth: true,
                    tickTone: .deep,
                    hitSlop: 18,
                    showsRail: true,
                    keepsRailVisible: true,
                    railEdge: .leading,
                    cancellationID: input.instrument.scrubCancellationID,
                    typedEntry: .decimal,
                    onScrubEnded: onScrubEnded
                )
            }

            repsRow
        }
    }

    private var unloadedInstrument: some View {
        VStack(alignment: .leading, spacing: Space.sm) {
            Text("REPS")
                .panelLegendType()
                .foregroundStyle(Ink.secondary)
                .accessibilityHidden(true)
            BareScrubber(
                value: $reps,
                range: RepCount.range,
                step: 1,
                pointsPerStep: 16,
                fontSize: density.heroFontSize(99),
                unit: "reps",
                unitFontSize: 18,
                numberColor: Ink.primary,
                unitColor: Ink.secondary,
                accessibilityLabel: "Reps",
                showsScrubHint: input.instrument.isActivePage,
                performsScrubNudge: input.instrument.isActivePage,
                fitsWidth: true,
                hitSlop: 12,
                showsRail: true,
                keepsRailVisible: true,
                railEdge: .leading,
                cancellationID: input.instrument.scrubCancellationID,
                readoutRole: .load,
                typedEntry: .integer,
                onScrubEnded: onScrubEnded
            )
        }
    }

    private var repsRow: some View {
        HStack(alignment: .center, spacing: Space.sm) {
            BareScrubber(
                value: $reps,
                range: RepCount.range,
                step: 1,
                pointsPerStep: 16,
                fontSize: density.heroFontSize(62),
                unit: "reps",
                unitFontSize: 14,
                numberColor: Ink.primary.opacity(Opacity.strong),
                unitColor: Ink.secondary,
                compactPrefix: "×",
                accessibilityLabel: "Reps",
                showsScrubHint: input.instrument.isActivePage,
                hitSlop: 6,
                showsRail: true,
                keepsRailVisible: true,
                railEdge: .leading,
                cancellationID: input.instrument.scrubCancellationID,
                readoutRole: .count,
                typedEntry: .integer,
                onScrubEnded: onScrubEnded
            )
            Spacer(minLength: 0)
        }
    }

    private func resistanceAccessibleLoadControl(
        @ViewBuilder content: () -> some View
    ) -> some View {
        ActiveResistanceAccessibleLoadControl(
            instrument: input.instrument,
            weight: weight,
            adjustResistance: adjustResistance,
            content: content
        )
    }
}
