//
//  SettingsSyncSection.swift
//  vivobody
//

import SwiftUI
import VivoKit

struct SettingsSyncWarning: View {
    let state: CloudSyncState

    var body: some View {
        if let warning {
            Label(warning, systemImage: "exclamationmark.triangle")
                .font(.subheadline)
                .foregroundStyle(Ink.secondary, Tint.primaryText)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var warning: String? {
        switch state {
        case .signedOut:
            "Sign in to iCloud in iOS Settings to sync your data."
        case .storageFull:
            "iCloud storage is full. Free up space to resume syncing."
        case .restricted:
            "iCloud is restricted on this device. Check your device restrictions to enable sync."
        case .checking, .on, .unavailable, .localOnly:
            nil
        }
    }
}
