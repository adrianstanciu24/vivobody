//
//  WeightScrubber.swift
//  vivobody
//
//  Unit-aware wrapper around BareScrubber's card and bare presentations
//  for weight values.
//  The bound canonical value is always in lb; this view reads the
//  user's WeightUnit preference, converts the value to the display
//  unit for scrubbing, and converts back on write. Step and range
//  default to the unit's gym-natural values (5 lb / 2.5 kg for
//  strength; 0.2 lb / 0.1 kg for body weight) so the scrubber's
//  feel matches the user's environment without per-call setup.
//

import SwiftUI
import VivoKit

struct WeightScrubber: View {
    /// Canonical pounds. The wrapper translates to/from the user's
    /// unit at the binding boundary so callers never see kg even
    /// when the user is scrubbing in kg.
    @Binding var canonicalWeight: Double

    /// What the scrubber is for. Strength uses larger step + range;
    /// body weight uses finer step + a tighter range tuned to human
    /// adult body-weight extremes.
    var purpose: Purpose = .strength

    /// Optional scrub increment in the CURRENT DISPLAY UNIT. Callers that
    /// expose an increment picker (for example first-launch body-weight
    /// setup) can override the purpose default without leaking unit
    /// conversion into their canonical-pound binding.
    var displayStep: Double? = nil

    /// Optional override for the underlying scrubber's range, in
    /// CANONICAL POUNDS. If supplied, it overrides the purpose's
    /// default; if nil, the purpose's range is used. Values are
    /// converted to display-unit at use time.
    var canonicalRange: ClosedRange<Double>? = nil

    /// Label shown above the value. Defaults to "Weight" for
    /// strength scrubbers; pass nil to hide the label entirely.
    var label: String? = "Weight"

    /// Drag points required per step (smaller = faster scrubbing).
    /// Defaults to 12 for cards; active-workout sites pass 8.
    var pointsPerStep: CGFloat = 12

    var valueFontSize: CGFloat = 64
    var verticalPadding: CGFloat = 28
    var presentation: Presentation = .card
    var showsScrubHint: Bool = false
    var performsScrubNudge: Bool = false
    /// Keeps the graduation rail visible as a persistent drag affordance.
    var keepsRailVisible: Bool = false
    /// Keeps the shared scrubber's established leading alignment unless a
    /// quiet calibration surface explicitly asks to center the value.
    var centersValue: Bool = false
    /// Opts in to tap-to-type exact entry on the decimal pad.
    var allowsTypedEntry: Bool = false
    /// Forwarded to the concrete scrubber so callers can flush coalesced
    /// persistence after the interaction settles.
    var onScrubEnded: () -> Void = {}

    enum Purpose {
        case strength
        case body
    }

    enum Presentation {
        case card
        case bare
    }

    @AppStorage(SettingsKey.weightUnit)
    private var unitRaw: String = SettingsDefaults.weightUnit

    private var unit: WeightUnit {
        WeightUnit(rawValue: unitRaw) ?? .lb
    }

    var body: some View {
        switch presentation {
        case .card:
            BareScrubber(
                value: displayBinding,
                range: displayRange,
                step: step,
                pointsPerStep: pointsPerStep,
                fontSize: valueFontSize,
                unit: unit.symbol,
                tickTone: .deep,
                presentation: .card,
                cardLabel: label,
                cardVerticalPadding: verticalPadding,
                typedEntry: allowsTypedEntry ? .decimal : nil,
                onScrubEnded: onScrubEnded
            )
        case .bare:
            BareScrubber(
                value: displayBinding,
                range: displayRange,
                step: step,
                pointsPerStep: pointsPerStep,
                fontSize: valueFontSize,
                unit: unit.symbol,
                unitFontSize: 16,
                accessibilityLabel: label ?? "Weight",
                showsScrubHint: showsScrubHint,
                performsScrubNudge: performsScrubNudge,
                fitsWidth: true,
                centersValue: centersValue,
                tickTone: .deep,
                hitSlop: 16,
                showsRail: true,
                keepsRailVisible: keepsRailVisible,
                typedEntry: allowsTypedEntry ? .decimal : nil,
                onScrubEnded: onScrubEnded
            )
        }
    }

    // MARK: - Bridging

    /// The scrubber operates entirely in display-unit values. On
    /// read we convert canonical → display; on write we convert
    /// display → canonical and store. The conversion is lossless
    /// to within a fraction of the unit's step size, so repeated
    /// round-trips don't drift values meaningfully.
    private var displayBinding: Binding<Double> {
        Binding(
            get: { WeightFormatter.toDisplay(canonicalWeight, unit: unit) },
            set: { newDisplay in
                canonicalWeight = WeightFormatter.toCanonical(newDisplay, unit: unit)
            }
        )
    }

    private var displayRange: ClosedRange<Double> {
        if let canonicalRange {
            return WeightFormatter.toDisplay(canonicalRange, unit: unit)
        }
        switch purpose {
        case .strength: return unit.strengthRange
        case .body: return unit.bodyWeightRange
        }
    }

    private var step: Double {
        if let displayStep, displayStep.isFinite, displayStep > 0 {
            return displayStep
        }
        switch purpose {
        case .strength: return unit.strengthStep
        case .body: return unit.bodyWeightStep
        }
    }
}
