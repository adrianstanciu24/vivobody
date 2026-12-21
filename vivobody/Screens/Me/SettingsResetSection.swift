//
//  SettingsResetSection.swift
//  vivobody
//
//  A full reset has a separate review step because deletion follows iCloud sync.
//

import SwiftUI
import VivoKit

struct SettingsResetSection: View {
    let appState: AppState
    let onRequestCatalogReset: () -> Void
    @Environment(\.catalogReady) private var catalogReady
    @State private var reviewing = false
    @State private var confirming = false
    @State private var error: SaveErrorBox?

    private var blocker: String? {
        catalogReady ? appState.workout.resetBlocker : "Wait for the exercise catalog to finish loading."
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.sm) {
            SettingsHeading(title: "Reset")
            Button(action: onRequestCatalogReset) {
                Label("Reset exercise catalog", systemImage: "arrow.counterclockwise")
                    .frame(maxWidth: .infinity, minHeight: Space.tapMin, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .disabled(!catalogReady)
            .accessibilityHint("Asks before removing custom exercises and edits")
            Divider()
            Button(role: .destructive) { reviewing = true } label: {
                Label("Reset all data", systemImage: "trash")
                    .frame(maxWidth: .infinity, minHeight: Space.tapMin, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .accessibilityIdentifier("resetAllData")
            .disabled(blocker != nil)
            .foregroundStyle(Tint.danger)
            if let blocker {
                Text(blocker).font(.footnote).foregroundStyle(Ink.secondary)
            }
        }
        .buttonStyle(.plain)
        .alert("Reset all Vivobody data?", isPresented: $reviewing) {
            Button("Continue", role: .destructive) { confirming = true }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This removes workouts, routines, body weight entries, custom exercises, favorites and edits. It restores the original catalog and settings. Export workout history first if you want a copy.")
        }
        .alert("Permanently delete your data?", isPresented: $confirming) {
            Button("Delete all data", role: .destructive) {
                do {
                    try appState.workout.resetAllData()
                } catch {
                    self.error = SaveErrorBox(error, situation: .deletion, title: "Couldn’t reset Vivobody")
                }
            }
            .disabled(blocker != nil)
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This deletes the data on this iPhone. Deletions sync to iCloud and your other devices when syncing is available. Data not yet downloaded may still appear later. This can’t be undone.")
        }
        .saveErrorAlert($error)
    }
}
