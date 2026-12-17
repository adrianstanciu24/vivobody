//
//  SettingsInteractionPolicy.swift
//  vivobody
//
//  Pure Settings presentation branches and ordered interaction plans.
//  SettingsScreen applies each command so UserDefaults, haptic,
//  and sheet effects retain one integration owner.
//

import Foundation
import VivoKit

nonisolated struct SettingsPreferenceDefaults: Equatable {
    let bodyDriftSpeed: BodyDriftSpeed
    let weightUnit: WeightUnit
    let defaultRestSeconds: Int
    let hapticsEnabled: Bool
    let restTimerSoundEnabled: Bool
}

nonisolated enum SettingsInteractionCommand: Equatable {
    case playSelectionHaptic
    case playSoftHaptic
    case setBodyDriftSpeed(BodyDriftSpeed)
    case setWeightUnit(WeightUnit)
    case setDefaultRestSeconds(Int)
    case setHapticsEnabled(Bool)
    case setRestTimerSoundEnabled(Bool)
    case showCatalogResetConfirmation
}

nonisolated enum SettingsInteractionPolicy {
    /// The visible order is part of the one-tap rest-selection contract.
    static let restOptions = [180, 120, 90, 60, 30]

    static var defaults: SettingsPreferenceDefaults {
        SettingsPreferenceDefaults(
            bodyDriftSpeed: BodyDriftSpeed(rawValue: SettingsDefaults.bodyDriftSpeed) ?? .low,
            weightUnit: WeightUnit(rawValue: SettingsDefaults.weightUnit) ?? .lb,
            defaultRestSeconds: SettingsDefaults.defaultRestSeconds,
            hapticsEnabled: SettingsDefaults.hapticsEnabled,
            restTimerSoundEnabled: SettingsDefaults.restTimerSoundEnabled
        )
    }

    static func selectBodyDriftSpeed(_ speed: BodyDriftSpeed) -> [SettingsInteractionCommand] {
        [.playSelectionHaptic, .setBodyDriftSpeed(speed)]
    }

    static func selectWeightUnit(_ unit: WeightUnit) -> [SettingsInteractionCommand] {
        [.playSelectionHaptic, .setWeightUnit(unit)]
    }

    static func selectDefaultRest(_ seconds: Int) -> [SettingsInteractionCommand] {
        [.playSelectionHaptic, .setDefaultRestSeconds(seconds)]
    }

    static func setHaptics(_ isEnabled: Bool) -> [SettingsInteractionCommand] {
        var commands: [SettingsInteractionCommand] = [.setHapticsEnabled(isEnabled)]
        if isEnabled {
            commands.append(.playSoftHaptic)
        }
        return commands
    }

    static func setRestTimerSound(_ isEnabled: Bool) -> [SettingsInteractionCommand] {
        [.setRestTimerSoundEnabled(isEnabled)]
    }

    static func requestCatalogReset() -> [SettingsInteractionCommand] {
        [.playSoftHaptic, .showCatalogResetConfirmation]
    }
}
