//
//  ActiveDurationInstrument.swift
//  vivobody
//
//  Duration-based working-set instrument leaves. Time remains the
//  hero while immutable resistance input determines the optional load row.
//

import SwiftUI
import VivoKit

struct ActiveDurationInstrument: View {
    let input: ActiveDurationInstrumentInput
    let stepMenu: ActiveStepMenu?
    @Binding var weight: Double
    @Binding var duration: Double
    let onScrubEnded: () -> Void
    let adjustResistance: (AccessibilityAdjustmentDirection) -> Void

    @Environment(\.activeExerciseCardDensity) private var density

    var body: some View {
        VStack(alignment: .leading, spacing: Space.sm) {
            Text(input.instrument.modality.durationLabel)
                .panelLegendType()
                .foregroundStyle(Ink.secondary)
            BareScrubber(
                value: $duration,
                range: DurationFormatter.loggedScrubRange,
                step: input.instrument.durationStep,
                pointsPerStep: 10,
                fontSize: density.heroFontSize(118),
                numberColor: Ink.primary,
                formatter: { DurationFormatter.string($0) },
                accessibilityLabel: input.instrument.modality.durationLabel,
                fitsWidth: true,
                hitSlop: 12,
                showsRail: true,
                cancellationID: input.instrument.scrubCancellationID,
                readoutRole: .timer,
                allowsDurationEntry: true,
                onScrubEnded: onScrubEnded
            )

            stepMenu
            loadControl
        }
    }

    @ViewBuilder
    private var loadControl: some View {
        switch input.instrument.resistanceStyle {
        case .unloaded:
            EmptyView()
        case .bodyweightAdded:
            bodyweightLoadControl
        case .enteredLoad:
            enteredLoadControl
        }
    }

    private var bodyweightLoadControl: some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            ActiveBodyweightLoadLegend()

            HStack(alignment: .lastTextBaseline, spacing: Space.sm) {
                Text("BW")
                    .font(Typography.metricLg)
                    .foregroundStyle(Ink.secondary)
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
                    fontSize: 32,
                    unit: input.instrument.unit.symbol,
                    unitFontSize: 13,
                    numberColor: Ink.secondary,
                    unitColor: Ink.secondary,
                    accessibilityLabel: input.instrument.loadInputLabel,
                    tickTone: .deep,
                    hitSlop: 18,
                    showsRail: true,
                    railEdge: .leading,
                    cancellationID: input.instrument.scrubCancellationID,
                    onScrubEnded: onScrubEnded
                )
            }
        }
    }

    private var enteredLoadControl: some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            if input.instrument.showsLoadInputLegend {
                Text(input.instrument.loadInputLabel)
                    .panelLegendType()
                    .foregroundStyle(Ink.secondary)
            }
            HStack(alignment: .lastTextBaseline, spacing: Space.sm) {
                if input.instrument.loadMode != .nonComparable {
                    Text(input.instrument.loadMode.inputOperatorSymbol)
                        .font(Typography.statValue)
                        .foregroundStyle(Ink.secondary)
                        .accessibilityHidden(true)
                }
                resistanceAccessibleLoadControl {
                    BareScrubber(
                        value: $weight,
                        range: input.instrument.unit.strengthRange,
                        step: input.instrument.weightStep,
                        pointsPerStep: 8,
                        fontSize: 46,
                        unit: input.instrument.loadUnit(for: weight),
                        unitFontSize: 14,
                        numberColor: Ink.secondary,
                        unitColor: Ink.secondary,
                        formatter: input.instrument.activeLoadFormatter,
                        accessibilityLabel: input.instrument.loadInputLabel,
                        tickTone: .deep,
                        hitSlop: 18,
                        showsRail: true,
                        railEdge: .leading,
                        cancellationID: input.instrument.scrubCancellationID,
                        onScrubEnded: onScrubEnded
                    )
                }
            }
            ActiveAssistanceDirectionHint(instrument: input.instrument)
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
