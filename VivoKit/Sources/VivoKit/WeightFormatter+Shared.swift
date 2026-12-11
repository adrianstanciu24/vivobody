//
//  WeightFormatter+Shared.swift
//  vivobody
//
//  The weight unit shared by the app and widgets, the one lb/kg conversion
//  factor, and compact formatting for widget payloads. The app adds its
//  scrubber and plate metadata to the same enum.
//

import Foundation

public enum WidgetWeightUnit: String, CaseIterable, Codable, Hashable, Identifiable, Sendable {
    case lb, kg

    public var id: String {
        rawValue
    }

    public var symbol: String {
        rawValue
    }

    public var defaultFractionDigits: Int {
        self == .lb ? 0 : 1
    }

    /// The international avoirdupois pound: exactly 0.45359237 kg. Apple's
    /// HealthKit uses the same constant.
    public static let kgPerLb: Double = 0.45359237
    public static let lbPerKg: Double = 1 / kgPerLb
}

public enum SharedWeightFormatter {
    public static func toDisplay(_ lb: Double, unit: WidgetWeightUnit) -> Double {
        switch unit {
        case .lb: lb
        case .kg: lb * WidgetWeightUnit.kgPerLb
        }
    }

    public static func toCanonical(_ display: Double, unit: WidgetWeightUnit) -> Double {
        switch unit {
        case .lb: display
        case .kg: display * WidgetWeightUnit.lbPerKg
        }
    }

    public static func string(
        _ lb: Double,
        unit: WidgetWeightUnit,
        fractionDigits: Int? = nil,
        includeUnit: Bool = true
    ) -> String {
        let display = toDisplay(lb, unit: unit)
        let digits = fractionDigits ?? unit.defaultFractionDigits
        let value = digits == 0
            ? "\(Int(display.rounded()))"
            : display.formatted(.number.precision(.fractionLength(digits)).grouping(.never))
        return includeUnit ? "\(value) \(unit.symbol)" : value
    }
}
