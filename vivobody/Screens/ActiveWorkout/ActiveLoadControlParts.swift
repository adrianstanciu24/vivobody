//
//  ActiveLoadControlParts.swift
//  vivobody
//
//  Load-row pieces shared by the reps and duration instruments: the
//  bodyweight legend, the resistance accessibility wrapper, and the
//  assistance direction hint.
//

import SwiftUI
import VivoKit

extension ActiveExerciseInstrumentInput {
    var showsLoadInputLegend: Bool {
        loadMode == .assistanceSubtracted || loadMode == .nonComparable
    }

    var activeLoadFormatter: ((Double) -> String)? {
        guard loadMode == .nonComparable else { return nil }
        return { loadText(for: $0) ?? "" }
    }
}

struct ActiveBodyweightLoadLegend: View {
    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text("Bodyweight")
                .panelLegendType()
                .foregroundStyle(Ink.secondary)
            Spacer(minLength: Space.lg)
            Text("Added load")
                .panelLegendType()
                .foregroundStyle(Ink.secondary)
        }
    }
}

/// Non-comparable resistance is a free-form number, so VoiceOver reads it as
/// one adjustable "Resistance" element instead of the scrubber's own value.
struct ActiveResistanceAccessibleLoadControl<Content: View>: View {
    let instrument: ActiveExerciseInstrumentInput
    let weight: Double
    let adjustResistance: (AccessibilityAdjustmentDirection) -> Void
    @ViewBuilder let content: Content

    var body: some View {
        if instrument.loadMode == .nonComparable {
            content
                .accessibilityRepresentation {
                    Text("Resistance")
                        .accessibilityValue(
                            instrument.resistanceAccessibilityValue(for: weight)
                        )
                        .accessibilityHint("Swipe up or down to change")
                        .accessibilityAdjustableAction(adjustResistance)
                }
        } else {
            content
        }
    }
}

struct ActiveAssistanceDirectionHint: View {
    let instrument: ActiveExerciseInstrumentInput

    var body: some View {
        if instrument.showsAssistanceDirection {
            Text("Less assistance = harder")
                .font(Typography.caption)
                .foregroundStyle(Ink.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("assistanceDirectionHint")
        }
    }
}
