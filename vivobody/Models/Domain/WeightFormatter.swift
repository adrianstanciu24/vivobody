//
//  WeightFormatter.swift
//  vivobody
//
//  Central conversion + display formatting for canonical-lb weight
//  values. Every display site and every scrubber binding routes
//  through here so units of measure stay consistent across the app.
//
//  Conventions:
//    • Storage value (input to `string`, `toDisplay`) is ALWAYS in lb.
//    • Display value (input to `toCanonical`, output of `toDisplay`)
//      is in the user's selected unit.
//    • Helpers take `WeightUnit` explicitly — the formatter is a
//      pure utility with no SwiftUI / UserDefaults dependency, so
//      it can be tested and reused outside view code.
//

import Foundation

enum WeightFormatter {
    // MARK: - Numeric conversion

    /// Convert a canonical pounds value to a value in the user's
    /// preferred unit, suitable for showing in a scrubber or label.
    nonisolated static func toDisplay(_ lb: Double, unit: WeightUnit) -> Double {
        switch unit {
        case .lb: lb
        case .kg: lb * WeightUnit.kgPerLb
        }
    }

    /// Convert a display-unit value (the user typed / scrubbed it
    /// in their unit) back to canonical lb for storage.
    nonisolated static func toCanonical(_ display: Double, unit: WeightUnit) -> Double {
        switch unit {
        case .lb: display
        case .kg: display * WeightUnit.lbPerKg
        }
    }

    // MARK: - Convenience: convert a closed range

    /// Same conversion applied to a closed range (used by the scrubber
    /// wrapper to translate a canonical-lb range into display-unit
    /// bounds for its underlying NumberScrubber).
    static func toDisplay(_ range: ClosedRange<Double>, unit: WeightUnit) -> ClosedRange<Double> {
        toDisplay(range.lowerBound, unit: unit) ... toDisplay(range.upperBound, unit: unit)
    }

    // MARK: - String formatting

    /// Format a canonical lb value as a display string like
    /// "135 lb" or "61.2 kg". Pass `fractionDigits` to override
    /// the unit's default precision (e.g. body weight should always
    /// show 1 fraction digit regardless of unit).
    nonisolated static func string(
        _ lb: Double,
        unit: WeightUnit,
        fractionDigits: Int? = nil,
        includeUnit: Bool = true
    ) -> String {
        let display = toDisplay(lb, unit: unit)
        let digits = fractionDigits ?? unit.defaultFractionDigits
        let valueString = formatValue(display, digits: digits)
        return includeUnit ? "\(valueString) \(unit.symbol)" : valueString
    }

    /// Format a delta value (still in canonical lb) with an explicit
    /// sign prefix. Positive values get "+", negatives get "−" via
    /// the negative number's natural minus.
    static func deltaString(
        _ lb: Double,
        unit: WeightUnit,
        fractionDigits: Int? = nil,
        includeUnit: Bool = true
    ) -> String {
        let display = toDisplay(lb, unit: unit)
        let digits = fractionDigits ?? unit.defaultFractionDigits
        let sign = display > 0 ? "+" : ""
        let valueString = "\(sign)\(formatValue(display, digits: digits))"
        return includeUnit ? "\(valueString) \(unit.symbol)" : valueString
    }

    /// Format a large total (e.g. session / lifetime volume) with
    /// thousands-separated grouping for clarity. Beyond 10,000 the
    /// value is compacted to "Xk" form so it never wraps in stat
    /// cards. Always whole numbers — volume's precision past the
    /// 1-unit mark is noise.
    static func volumeString(_ lb: Double, unit: WeightUnit) -> String {
        let display = toDisplay(lb, unit: unit)
        if display >= 10000 {
            return "\(compactValue(display / 1000))k \(unit.symbol)"
        }
        return "\(groupedWholeValue(display)) \(unit.symbol)"
    }

    /// Volume value alone (no unit suffix) — for cards that already
    /// render the unit as a separate label.
    static func volumeValue(_ lb: Double, unit: WeightUnit) -> String {
        let display = toDisplay(lb, unit: unit)
        if display >= 1_000_000 {
            return "\(compactValue(display / 1_000_000))M"
        }
        if display >= 10000 {
            return "\(compactValue(display / 1000))k"
        }
        return groupedWholeValue(display)
    }

    /// Whole-number volume without compacting thousands. Reserved for wide
    /// hero readouts where the existing UI promises the full grouped value.
    static func fullVolumeValue(_ lb: Double, unit: WeightUnit) -> String {
        groupedWholeValue(toDisplay(lb, unit: unit))
    }

    // MARK: - Internals

    private nonisolated static func formatValue(_ value: Double, digits: Int) -> String {
        if digits == 0 {
            return "\(Int(value.rounded()))"
        }
        return value.formatted(.number.precision(.fractionLength(digits)).grouping(.never))
    }

    /// The mantissa of a "k" / "M" compact figure: whole when exact,
    /// otherwise one fraction digit with the locale's decimal separator.
    private static func compactValue(_ value: Double) -> String {
        value.truncatingRemainder(dividingBy: 1) == 0
            ? "\(Int(value))"
            : value.formatted(.number.precision(.fractionLength(1)).grouping(.never))
    }

    private static func groupedWholeValue(_ value: Double) -> String {
        Int(value).formatted(.number)
    }
}
