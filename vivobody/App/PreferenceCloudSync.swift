//
//  PreferenceCloudSync.swift
//  vivobody
//
//  Mirrors portable preferences and the deleted-bundled-exercise list
//  between UserDefaults and iCloud key-value storage, so a new device starts
//  with the same settings. Device-bound state (notification permission,
//  onboarding, caches, widget bookkeeping) stays local.
//

import Foundation
import VivoKit

@MainActor
enum PreferenceCloudSync {
    private static let syncedKeys: Set<String> = [
        SettingsKey.hapticsEnabled,
        SettingsKey.restTimerSoundEnabled,
        SettingsKey.defaultRestSeconds,
        SettingsKey.weightUnit,
        SettingsKey.bodyDriftSpeed,
        SettingsKey.hiddenBundledCatalogIDs,
    ]

    private static let syncedKeyPrefixes = [
        SettingsKey.weightStepPrefix,
        SettingsKey.durationStepPrefix,
    ]

    private static var observers: [any NSObjectProtocol] = []
    private static var pendingPush: Task<Void, Never>?
    private static var onRemoteChange: (@MainActor () -> Void)?

    static func resetPreferences() {
        pendingPush?.cancel()
        let defaults = UserDefaults.standard
        let cloud = observers.isEmpty ? nil : NSUbiquitousKeyValueStore.default
        var keys = Set(defaults.dictionaryRepresentation().keys)
        if let cloud {
            keys.formUnion(cloud.dictionaryRepresentation.keys)
        }
        for key in keys where syncedKeyPrefixes.contains(where: { key.hasPrefix($0) }) {
            defaults.removeObject(forKey: key)
            cloud?.removeObject(forKey: key)
        }
        defaults.set(SettingsDefaults.hapticsEnabled, forKey: SettingsKey.hapticsEnabled)
        defaults.set(SettingsDefaults.restTimerSoundEnabled, forKey: SettingsKey.restTimerSoundEnabled)
        defaults.set(SettingsDefaults.defaultRestSeconds, forKey: SettingsKey.defaultRestSeconds)
        defaults.set(SettingsDefaults.weightUnit, forKey: SettingsKey.weightUnit)
        defaults.set(SettingsDefaults.bodyDriftSpeed, forKey: SettingsKey.bodyDriftSpeed)
        for key in [SettingsKey.restNotificationsEnabled, SettingsKey.hasSeenRestNotificationPrimer,
                    SettingsKey.hasScrubbedNumber, SettingsKey.spotlightReindexFingerprint]
        {
            defaults.removeObject(forKey: key)
        }
        if let cloud {
            pushLocalValues()
            cloud.synchronize()
        }
    }

    /// Cloud values win at launch: the key-value store's local cache already
    /// holds this device's earlier changes, so anything newer in it came from
    /// another device. Keys iCloud lacks are then uploaded.
    static func start(onRemoteChange: @escaping @MainActor () -> Void) {
        guard observers.isEmpty else { return }
        self.onRemoteChange = onRemoteChange
        let cloud = NSUbiquitousKeyValueStore.default
        let center = NotificationCenter.default

        observers.append(center.addObserver(
            forName: NSUbiquitousKeyValueStore.didChangeExternallyNotification,
            object: cloud,
            queue: .main
        ) { notification in
            let keys = notification.userInfo?[NSUbiquitousKeyValueStoreChangedKeysKey]
                as? [String] ?? []
            MainActor.assumeIsolated { applyCloudValues(for: keys) }
        })
        observers.append(center.addObserver(
            forName: UserDefaults.didChangeNotification,
            object: nil,
            queue: .main
        ) { _ in
            MainActor.assumeIsolated { schedulePush() }
        })

        cloud.synchronize()
        applyCloudValues(for: Array(cloud.dictionaryRepresentation.keys))
        pushLocalValues()
    }

    private static func isSynced(_ key: String) -> Bool {
        syncedKeys.contains(key) || syncedKeyPrefixes.contains { key.hasPrefix($0) }
    }

    /// Only explicit remote deletions of per-exercise steps propagate.
    /// A fresh install's missing local keys never erase another device's choices.
    private static func applyCloudValues(for keys: [String]) {
        let cloud = NSUbiquitousKeyValueStore.default
        let defaults = UserDefaults.standard
        var changedKeys: Set<String> = []
        for key in keys where isSynced(key) {
            guard let value = cloud.object(forKey: key) else {
                if syncedKeyPrefixes.contains(where: { key.hasPrefix($0) }) {
                    defaults.removeObject(forKey: key)
                    changedKeys.insert(key)
                }
                continue
            }
            guard !isEqual(defaults.object(forKey: key), value) else { continue }
            defaults.set(value, forKey: key)
            changedKeys.insert(key)
        }
        guard !changedKeys.isEmpty else { return }

        if changedKeys.contains(SettingsKey.weightUnit) {
            WidgetSnapshotWriter.mirrorPreferences(unit: .current)
        }
        onRemoteChange?()
    }

    /// UserDefaults posts its change notification for every write in the
    /// process, so uploads are coalesced.
    private static func schedulePush() {
        pendingPush?.cancel()
        pendingPush = Task { @MainActor in
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled else { return }
            pushLocalValues()
        }
    }

    private static func pushLocalValues() {
        let cloud = NSUbiquitousKeyValueStore.default
        var didChange = false
        for (key, value) in UserDefaults.standard.dictionaryRepresentation()
            where isSynced(key) && !isEqual(cloud.object(forKey: key), value)
        {
            cloud.set(value, forKey: key)
            didChange = true
        }
        if didChange {
            cloud.synchronize()
        }
    }

    private static func isEqual(_ lhs: Any?, _ rhs: Any?) -> Bool {
        switch (lhs, rhs) {
        case (nil, nil):
            true
        case let (lhs?, rhs?):
            (lhs as? NSObject)?.isEqual(rhs) ?? false
        default:
            false
        }
    }
}
