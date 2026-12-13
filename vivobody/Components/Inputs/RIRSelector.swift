//
//  RIRSelector.swift
//  vivobody
//
//  Picks reps-in-reserve for a set — how many more reps the lifter
//  felt they had left at the end. A 0…5 pill (0 = to failure, 5 =
//  many left in the tank); 0…5 is the usable RIR range, beyond which
//  the self-estimate is noise. Reuses the app's standard SegmentedPicker
//  pill so it reads like every other "pick one of a small set" control
//  (weight step, units). A plain-language label names what the pill's
//  selected number measures without requiring the RIR abbreviation.
//  A `nil` value means the set is unrated: no segment is highlighted,
//  so the pill never shows a value that would not be recorded.
//

import SwiftUI
import VivoKit

struct RIRSelector: View {
    @Binding var value: Int?
    var instrument = false

    private let options = Array(0 ... 5)

    /// Chip / echo label for a stored RIR value. The top of the scale
    /// is open-ended ("5+") because RIR above 5 is indistinguishable
    /// from failure-distance standpoint — 5 and 10 reps in the tank
    /// both just mean "well short of failure." Single source of truth
    /// so the pill and "Last …" echo read alike.
    nonisolated static func displayLabel(_ value: Int) -> String {
        value >= 5 ? "5+" : "\(value)"
    }

    /// Every value uses the same recorded click. The haptic remains graded
    /// by effort, with 0, to failure, landing as a heavier impact.
    private static func effortFeedback(for rir: Int) {
        Haptics.rir(rir)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.sm) {
            if instrument {
                Text("Reps left in the tank").font(.system(.callout, weight: .medium))
                scale
            } else {
                HStack(alignment: .firstTextBaseline, spacing: Space.sm) {
                    Text("Reps")
                        .panelLegendType()
                        .foregroundStyle(Ink.secondary)
                    Text("left in the tank")
                        .font(Typography.caption)
                        .foregroundStyle(Ink.secondary)
                }

                SegmentedPicker(
                    selection: $value,
                    options: options,
                    feedback: { Self.effortFeedback(for: $0) },
                    feedbackOnReselection: true,
                    label: { Self.displayLabel($0) }
                )
            }
        }
        // This control is already compact. Preserve its ideal vertical
        // footprint when a long exercise name makes the fixed workout
        // panel negotiate for space; the hero or completion action can
        // yield instead.
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityRepresentation {
            // -1 is the unrated position, so the first increment lands on
            // 0 instead of skipping past a value the pill never showed.
            Slider(value: accessibilitySliderBinding, in: -1 ... 5, step: 1) {
                Text("Reps left in the tank")
            }
            .accessibilityValue(accessibilityValue)
            .accessibilityHint("Swipe up or down to change")
        }
    }

    private var scale: some View {
        HStack(spacing: 0) {
            ForEach(options, id: \.self) { option in
                if option != 0 {
                    Rectangle()
                        .fill(Ink.tertiary.opacity(0.35))
                        .frame(height: 0.75)
                }
                Button {
                    value = option
                    Self.effortFeedback(for: option)
                } label: {
                    Text(Self.displayLabel(option))
                        .font(.system(.body, weight: value == option ? .semibold : .regular))
                        .foregroundStyle(value == option ? Ink.primary : Ink.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.65)
                        .frame(width: Space.tapMin, height: Space.tapMin)
                        .contentShape(Rectangle())
                        .background {
                            if value == option {
                                Circle().strokeBorder(Tint.primary, lineWidth: 1)
                                    .shadow(color: Tint.primary.opacity(0.36), radius: 5)
                                    .overlay(alignment: .top) { InstrumentLamp(size: 5).offset(y: -2) }
                            }
                        }
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var accessibilityValue: String {
        switch value {
        case nil: "Not rated"
        case 0: "0, to failure"
        case 5: "5 or more reps left in the tank"
        case let value?: "\(CountLabel.string(value, "rep")) left in the tank"
        }
    }

    private var accessibilitySliderBinding: Binding<Double> {
        Binding(
            get: { Double(value ?? -1) },
            set: { newValue in
                guard newValue.isFinite else { return }
                let next = min(5, Int(newValue.rounded()))
                // A rating cannot be cleared, matching the pill.
                guard next >= 0, next != value else { return }
                value = next
                Self.effortFeedback(for: next)
            }
        )
    }
}

#Preview("RIR Selector") {
    @Previewable @State var rir: Int?
    return VStack(spacing: Space.xxl) {
        RIRSelector(value: $rir)
        Text("Current: \(rir.map { "\($0) RIR" } ?? "not rated")")
            .font(.system(.body, design: .monospaced))
            .foregroundStyle(.white.opacity(0.6))
    }
    .padding(Space.xxl)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(Color.black.ignoresSafeArea())
    .preferredColorScheme(.dark)
}
