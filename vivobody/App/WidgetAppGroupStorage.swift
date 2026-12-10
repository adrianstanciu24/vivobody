//
//  WidgetAppGroupStorage.swift
//  vivobody
//
//  Reads and writes the widget payloads and mirrored preferences in the
//  shared App Group defaults. WidgetSnapshotWriter decides when to publish
//  and which timelines to reload; this type only touches storage.
//

import Foundation
import VivoKit

enum WidgetAppGroupStorage {
    /// Raw values are the diagnostic outcome names.
    enum WriteOutcome: String {
        case written = "success"
        case unchanged
        case failed = "failure"
    }

    private static var defaults: UserDefaults? {
        UserDefaults(suiteName: WidgetShared.appGroup)
    }

    /// Avoid asking WidgetKit to reload when the encoded payload already
    /// matches the App Group. This removes the duplicate empty-state reload
    /// produced by onboarding publication followed by session restoration.
    static func write<Snapshot: Codable & Equatable>(
        _ snapshot: Snapshot,
        key: String
    ) -> WriteOutcome {
        guard
            let defaults,
            let data = WidgetSnapshotCodec.encode(snapshot)
        else { return .failed }
        let previous = WidgetSnapshotCodec.decode(
            Snapshot.self,
            from: defaults.data(forKey: key)
        )
        guard previous != snapshot else { return .unchanged }
        defaults.set(data, forKey: key)
        return .written
    }

    static func encode(_ snapshot: some Codable) -> Data? {
        WidgetSnapshotCodec.encode(snapshot)
    }

    /// Encode every payload before mutating the App Group. This keeps
    /// the stored fingerprint honest: it advances only after a complete
    /// snapshot set was available and published.
    static func publish(
        _ snapshots: [(key: String, data: Data?)]
    ) -> Bool {
        guard
            let defaults,
            snapshots.allSatisfy({ $0.data != nil })
        else { return false }
        for snapshot in snapshots {
            guard let data = snapshot.data else { return false }
            defaults.set(data, forKey: snapshot.key)
        }
        return true
    }

    /// Stores the appearance and returns whether it differed from the
    /// stored value.
    static func setAppearance(_ appearance: AppAppearance) -> Bool {
        guard let defaults else { return false }
        let didChange = defaults.string(forKey: WidgetShared.appearanceKey)
            != appearance.rawValue
        defaults.set(appearance.rawValue, forKey: WidgetShared.appearanceKey)
        return didChange
    }

    /// Delete App Group payloads that no release writes anymore, including
    /// the former template-name list.
    static func removeRetiredKeys() {
        guard let defaults else { return }
        for key in WidgetShared.retiredKeys {
            defaults.removeObject(forKey: key)
        }
    }

    static func setProEntitlement(_ isPro: Bool) {
        defaults?.set(isPro, forKey: WidgetShared.proUnlockedKey)
    }

    static func setWeightUnit(_ unit: WeightUnit) {
        defaults?.set(unit.rawValue, forKey: WidgetShared.weightUnitKey)
    }
}
