//
//  ActiveDurationInstrument.swift
//  vivobody
//
//  Duration-based active and completed instrument leaves. Time remains the
//  hero while immutable resistance input determines the optional load row.
//

import SwiftUI
import VivoKit

struct ActiveDurationInstrument: View {
    let input: ActiveDurationInstrumentInput
    @Binding var weight: Double
    @Binding var duration: Double
    let onScrubEnded: () -> Void
    let adjustResistance: (AccessibilityAdjustmentDirection) -> Void

    @Environment(\.activeExerciseCardDensity) private var density

    var body: some View {
        switch input.phase {
        case .active:
            activeInstrument
        case let .completed(completed):
            completedInstrument(completed)
        }
    }

    private var activeInstrument: some View {
        VStack(alignment: .leading, spacing: Space.sm) {
            Text(input.instrument.modality.durationLabel)
                .panelLegendType()
                .foregroundStyle(Ink.secondary)
            BareScrubber(
                value: $duration,
                range: DurationFormatter.loggedScrubRange,
                step: input.instrument.durationStep,
                pointsPerStep: 10,
                fontSize: density.heroFontSize(104),
                numberColor: Ink.primary,
                formatter: { DurationFormatter.string($0) },
                accessibilityLabel: input.instrument.modality.durationLabel,
                showsScrubHint: input.instrument.isActivePage,
                performsScrubNudge: input.instrument.isActivePage,
                fitsWidth: true,
                hitSlop: 12,
                showsRail: true,
                keepsRailVisible: true,
                cancellationID: input.instrument.scrubCancellationID,
                typedEntry: .duration,
                onScrubEnded: onScrubEnded
            )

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
            HStack(alignment: .firstTextBaseline) {
                Text("Bodyweight")
                    .panelLegendType()
                    .foregroundStyle(Ink.secondary)
                Spacer(minLength: Space.lg)
                Text("Added load")
                    .panelLegendType()
                    .foregroundStyle(Ink.secondary)
            }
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
                    showsScrubHint: input.instrument.isActivePage,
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
        }
    }

    private var enteredLoadControl: some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            if input.instrument.loadMode == .assistanceSubtracted
                || input.instrument.loadMode == .nonComparable
            {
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
                        formatter: activeLoadFormatter,
                        accessibilityLabel: input.instrument.loadInputLabel,
                        showsScrubHint: input.instrument.isActivePage,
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
            }
            assistanceDirectionHint
        }
    }

    private func completedInstrument(_ completed: ActiveCompletedDurationInput) -> some View {
        VStack(alignment: .leading, spacing: Space.sm) {
            Text(completed.durationLabel)
                .panelLegendType()
                .foregroundStyle(Ink.secondary)
            Text(completed.timeText)
                .font(.system(size: density.heroFontSize(104), weight: .bold))
                .foregroundStyle(Tint.primaryText)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.5)
            if let loadText = completed.loadText {
                HStack(alignment: .lastTextBaseline, spacing: Space.sm) {
                    Text(loadText)
                        .font(Typography.metricLg)
                        .foregroundStyle(Tint.primaryText.opacity(Opacity.strong))
                        .monospacedDigit()
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(completed.accessibilityLabel)
    }

    @ViewBuilder
    private func resistanceAccessibleLoadControl(
        @ViewBuilder content: () -> some View
    ) -> some View {
        if input.instrument.loadMode == .nonComparable {
            content()
                .accessibilityRepresentation {
                    Text("Resistance")
                        .accessibilityValue(
                            input.instrument.resistanceAccessibilityValue(
                                for: weight
                            )
                        )
                        .accessibilityHint("Swipe up or down to change")
                        .accessibilityAdjustableAction(adjustResistance)
                }
        } else {
            content()
        }
    }

    @ViewBuilder
    private var assistanceDirectionHint: some View {
        if input.instrument.showsAssistanceDirection {
            Text("Less assistance = harder")
                .font(Typography.caption)
                .foregroundStyle(Ink.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("assistanceDirectionHint")
        }
    }

    private var activeLoadFormatter: ((Double) -> String)? {
        guard input.instrument.loadMode == .nonComparable else { return nil }
        return { input.instrument.loadText(for: $0) ?? "" }
    }
}
