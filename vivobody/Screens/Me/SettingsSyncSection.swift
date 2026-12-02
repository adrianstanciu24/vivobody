//
//  SettingsSyncSection.swift
//  vivobody
//
//  Read-only iCloud sync status in Settings. Sync is always on when the
//  device's iCloud account allows it, so the row explains the current state
//  instead of offering a switch.
//

import SwiftUI
import VivoKit

struct SettingsSyncSection: View {
    let state: CloudSyncState

    var body: some View {
        VStack(alignment: .leading, spacing: Space.md) {
            SectionHeader(title: "iCloud")

            HStack(spacing: Space.md) {
                VStack(alignment: .leading, spacing: Space.xs) {
                    Text("iCloud Sync")
                        .font(Typography.sectionHeading)
                        .foregroundStyle(Ink.primary)
                    Text(detail)
                        .font(Typography.caption)
                        .foregroundStyle(Ink.tertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: Space.md)
                Text(status)
                    .font(Typography.sectionLabel)
                    .foregroundStyle(state == .on ? Ink.primary : Ink.tertiary)
            }
            .padding(.horizontal, Space.lg)
            .padding(.vertical, Space.md)
            .frame(maxWidth: .infinity, minHeight: Space.rowMin, alignment: .leading)
            .contentCard()
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("iCloud Sync")
            .accessibilityValue("\(status). \(detail)")
            .accessibilityIdentifier("settingsICloudSync")
        }
    }

    private var status: String {
        switch state {
        case .checking: "Checking"
        case .on: "On"
        case .signedOut, .restricted, .localOnly: "Off"
        case .unavailable, .storageFull: "Paused"
        }
    }

    private var detail: String {
        switch state {
        case .checking:
            "Looking for your iCloud account"
        case .on:
            "Workouts, templates, exercises, and settings sync to your other devices"
        case .signedOut:
            "Sign in to iCloud in the Settings app to sync your data"
        case .restricted:
            "iCloud is restricted on this device"
        case .unavailable:
            "iCloud isn't available right now. Changes sync when it's back"
        case .storageFull:
            "Your iCloud storage is full. New changes stay on this device"
        case .localOnly:
            "This session keeps data only on this device"
        }
    }
}
