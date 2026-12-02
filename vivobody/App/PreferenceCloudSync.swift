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
        SettingsKey.soundsEnabled,
        SettingsKey.defaultRestSeconds,
        SettingsKey.weightUnit,
        SettingsKey.appearance,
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

    /// Removals never propagate in either direction. A fresh install has no
    /// local values, and mirroring that absence would erase the user's
    /// settings everywhere.
    private static func applyCloudValues(for keys: [String]) {
        let cloud = NSUbiquitousKeyValueStore.default
        let defaults = UserDefaults.standard
        var changedKeys: Set<String> = []
        for key in keys where isSynced(key) {
            guard let value = cloud.object(forKey: key),
                  !isEqual(defaults.object(forKey: key), value)
            else { continue }
            defaults.set(value, forKey: key)
            changedKeys.insert(key)
        }
        guard !changedKeys.isEmpty else { return }

        if changedKeys.contains(SettingsKey.appearance) {
            let raw = defaults.string(forKey: SettingsKey.appearance) ?? SettingsDefaults.appearance
            AppearanceSideEffects.sync(AppAppearance(rawValue: raw) ?? .system)
        }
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
