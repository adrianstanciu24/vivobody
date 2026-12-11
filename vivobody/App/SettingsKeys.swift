//
//  SettingsKeys.swift
//  vivobody
//
//  Single source of truth for UserDefaults keys + defaults so the
//  values can't drift between the screen that writes them (MeScreen)
//  and the code that reads them (Haptics, future RestTimer).
//

import SwiftUI
import VivoKit

nonisolated enum SettingsKey {
    static let hapticsEnabled = "settings.hapticsEnabled"
    /// Bool — whether UI sounds accompany the haptic atoms/patterns.
    /// Read fresh by Sounds on every emission, independent of the
    /// haptics toggle. The .ambient audio session means the ring/
    /// silent switch still mutes sounds even when this is on.
    static let soundsEnabled = "settings.soundsEnabled"
    static let defaultRestSeconds = "settings.defaultRestSeconds"
    /// Bool — whether Vivobody should schedule a local alert when a rest
    /// finishes while the app is backgrounded. Fresh installs remain off
    /// until the user explicitly enables the first-rest primer or Settings.
    static let restNotificationsEnabled = "settings.restNotificationsEnabled"
    /// Bool — whether the contextual first-rest explanation has been acted
    /// on. The system permission prompt is never used as the explanation.
    static let hasSeenRestNotificationPrimer = "settings.hasSeenRestNotificationPrimer"
    /// Stores `WeightUnit.rawValue` ("lb" or "kg"). Read via
    /// @AppStorage at every weight display + scrubber so flipping
    /// the toggle updates all surfaces synchronously.
    static let weightUnit = "settings.weightUnit"
    /// Per-exercise weight increment. Bundled exercises use their stable
    /// catalog ID so the preference survives a catalog reset; custom
    /// exercises fall back to their installation-local SwiftData UUID.
    static func weightStep(catalogID: String?, catalogItemID: UUID) -> String {
        if let catalogID, !catalogID.isEmpty {
            return "\(weightStepPrefix)catalog.\(catalogID)"
        }
        return "\(weightStepPrefix)custom.\(catalogItemID.uuidString)"
    }

    /// Per-exercise duration scrub step in seconds, keyed like `weightStep`.
    static func durationStep(catalogID: String?, catalogItemID: UUID) -> String {
        if let catalogID, !catalogID.isEmpty {
            return "\(durationStepPrefix)catalog.\(catalogID)"
        }
        return "\(durationStepPrefix)custom.\(catalogItemID.uuidString)"
    }

    static let weightStepPrefix = "settings.weightStep."
    static let durationStepPrefix = "settings.durationStep."

    /// Stores `AppAppearance.rawValue`. Read via @AppStorage at the
    /// app root to drive `.preferredColorScheme`; "system" defers to
    /// the OS.
    static let appearance = "settings.appearance"
    /// Bool — whether the first-launch welcome screen has been
    /// completed. Gates AppRoot between OnboardingScreen and the main
    /// tab hierarchy; flips true the moment the user taps Start.
    static let onboardingCompleted = "settings.onboardingCompleted"
    /// Bool — whether this device finished its first iCloud import. Until
    /// then a launch with no workouts shows the restore status. Device-bound,
    /// so it is never synced.
    static let cloudRestoreChecked = "settings.cloudRestoreChecked"
    /// Bool — whether the user has ever performed a real vertical
    /// scrub on a number scrubber. Gates the in-context first-use
    /// affordance (nudge animation + faint chevrons) so it appears
    /// only until the user drags a number once, then never again.
    /// Teaches the drag-to-adjust gesture without an onboarding
    /// wizard, which the product principles cut outright.
    static let hasScrubbedNumber = "settings.hasScrubbedNumber"
    /// String — marketing version plus generated-catalog fingerprint from the
    /// last full Spotlight reindex.
    static let spotlightReindexFingerprint = "settings.spotlightReindexFingerprint"
    /// String — generated-catalog fingerprint from the last successful
    /// bundled-row reconciliation.
    static let catalogReconciliationFingerprint = "settings.catalogReconciliationFingerprint"
    /// [String] — bundled catalog IDs the user explicitly removed. Launch
    /// reconciliation respects these until Reset Exercise Catalog clears them.
    static let hiddenBundledCatalogIDs = "settings.hiddenBundledCatalogIDs"
    /// Stores `BodyDriftSpeed.rawValue`. Read via @AppStorage inside
    /// `RotatableBodyModel`, so changing it retargets the idle
    /// turntable everywhere the figure is on screen.
    static let bodyDriftSpeed = "settings.bodyDriftSpeed"
    /// Bool — whether the App Store review prompt has ever been
    /// requested. Gates ReviewRequestController: the system prompt is
    /// requested at most once, after the 20th archived workout.
    static let hasRequestedAppReview = "settings.hasRequestedAppReview"
    /// Bool — last known Pro entitlement, mirrored by ProStore so the UI
    /// does not flash locked on a cold offline launch. A render hint only:
    /// StoreKit's current entitlements overwrite it on every launch.
    static let proUnlockedCache = "settings.proUnlockedCache"
    /// Monotonic revision for data consumed by the full widget
    /// snapshot set. Relevant mutation paths advance it only after
    /// their SwiftData save succeeds.
    static let widgetDatasetRevision = "widgets.datasetRevision"
    /// Fingerprint of the last complete App Group snapshot publish.
    /// It also carries date- and preference-based inputs that can
    /// change without a SwiftData mutation.
    static let widgetSnapshotFingerprint = "widgets.snapshotFingerprint"
}

nonisolated enum SettingsDefaults {
    static let hapticsEnabled = true
    static let soundsEnabled = true
    static let defaultRestSeconds = 120
    static let restNotificationsEnabled = false
    static let hasSeenRestNotificationPrimer = false
    /// Follows the device region until the user picks a unit; onboarding
    /// writes the resolved value so a later region change cannot flip it.
    static var weightUnit: String {
        let unit: WeightUnit = Locale.current.measurementSystem == .us ? .lb : .kg
        return unit.rawValue
    }

    static let appearance = AppAppearance.system.rawValue
    static let onboardingCompleted = false
    static let hasScrubbedNumber = false
    static let bodyDriftSpeed = BodyDriftSpeed.low.rawValue
    static let proUnlockedCache = false
}

/// Typed reads and writes for the keys above, so call sites outside
/// @AppStorage share one decoding and one default per preference.
nonisolated extension UserDefaults {
    var hapticsEnabled: Bool {
        object(forKey: SettingsKey.hapticsEnabled) as? Bool ?? SettingsDefaults.hapticsEnabled
    }

    var soundsEnabled: Bool {
        object(forKey: SettingsKey.soundsEnabled) as? Bool ?? SettingsDefaults.soundsEnabled
    }

    var defaultRestSeconds: Int {
        object(forKey: SettingsKey.defaultRestSeconds) as? Int ?? SettingsDefaults.defaultRestSeconds
    }

    /// Nil until the user or the legacy-permission migration stores a
    /// choice, which callers treat differently from an explicit off.
    var restNotificationsPreference: Bool? {
        get { object(forKey: SettingsKey.restNotificationsEnabled) as? Bool }
        set { set(newValue, forKey: SettingsKey.restNotificationsEnabled) }
    }

    var weightUnit: WeightUnit {
        WeightUnit(rawValue: string(forKey: SettingsKey.weightUnit) ?? SettingsDefaults.weightUnit) ?? .lb
    }

    var appearance: AppAppearance {
        AppAppearance(rawValue: string(forKey: SettingsKey.appearance) ?? SettingsDefaults.appearance) ?? .system
    }

    var cloudRestoreChecked: Bool {
        get { bool(forKey: SettingsKey.cloudRestoreChecked) }
        set { set(newValue, forKey: SettingsKey.cloudRestoreChecked) }
    }

    var hasRequestedAppReview: Bool {
        get { bool(forKey: SettingsKey.hasRequestedAppReview) }
        set { set(newValue, forKey: SettingsKey.hasRequestedAppReview) }
    }

    var proUnlockedCache: Bool {
        get { bool(forKey: SettingsKey.proUnlockedCache) }
        set { set(newValue, forKey: SettingsKey.proUnlockedCache) }
    }

    var spotlightReindexFingerprint: String? {
        get { string(forKey: SettingsKey.spotlightReindexFingerprint) }
        set { set(newValue, forKey: SettingsKey.spotlightReindexFingerprint) }
    }

    var widgetDatasetRevision: Int {
        get { integer(forKey: SettingsKey.widgetDatasetRevision) }
        set { set(newValue, forKey: SettingsKey.widgetDatasetRevision) }
    }

    var widgetSnapshotFingerprint: String? {
        get { string(forKey: SettingsKey.widgetSnapshotFingerprint) }
        set { set(newValue, forKey: SettingsKey.widgetSnapshotFingerprint) }
    }
}

/// One-time defaults fixes for installs that predate a default change.
@MainActor
enum LegacySettingsMigration {
    /// Installs that finished onboarding before the weight-unit default
    /// followed the region never stored a unit and saw pounds. Pin that so
    /// the region-based default cannot switch them to kilograms.
    static func pinPreviousWeightUnitDefault(defaults: UserDefaults = .standard) {
        guard defaults.bool(forKey: SettingsKey.onboardingCompleted),
              defaults.object(forKey: SettingsKey.weightUnit) == nil
        else { return }
        defaults.set(WeightUnit.lb.rawValue, forKey: SettingsKey.weightUnit)
        WidgetSnapshotWriter.mirrorPreferences(unit: .lb)
    }
}

/// How fast the 3D body model idles on its turntable. `low` is the
/// default — one revolution in fifteen seconds, so every side comes
/// around without the user dragging. Each step up doubles it.
nonisolated enum BodyDriftSpeed: String, CaseIterable, Identifiable {
    case low
    case medium
    case high

    var id: String {
        rawValue
    }

    var label: String {
        switch self {
        case .low: "Low"
        case .medium: "Medium"
        case .high: "High"
        }
    }

    /// One full idle revolution takes this long.
    var secondsPerRevolution: Double {
        switch self {
        case .low: 15
        case .medium: 7.5
        case .high: 3.75
        }
    }

    /// Idle angular speed in radians/second, derived from the above.
    var radiansPerSecond: Float {
        Float(2 * Double.pi / secondsPerRevolution)
    }
}

/// The user's colour-scheme preference. `system` follows the OS;
/// `light`/`dark` pin it. Maps to the optional `ColorScheme` SwiftUI
/// expects at `.preferredColorScheme` (nil = follow system).
typealias AppAppearance = WidgetAppearance

extension WidgetAppearance {
    var label: String {
        switch self {
        case .system: "System"
        case .light: "Light"
        case .dark: "Dark"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}
