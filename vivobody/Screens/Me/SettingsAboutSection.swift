//
//  SettingsAboutSection.swift
//  vivobody
//
//  Stateless Settings contact rows. URL and mail presentation remain
//  in SettingsScreen and arrive as explicit actions.
//

import SwiftUI
import VivoKit

struct SettingsAboutSection: View {
    let onOpenPrivacyPolicy: () -> Void
    let onComposeSupportMail: () -> Void
    let onRequestCatalogReset: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SettingsHeading(title: "About")
                .padding(.bottom, Space.sm)
            link("Privacy policy", action: onOpenPrivacyPolicy)
                .accessibilityHint("Opens in this app")
            link("Contact support", action: onComposeSupportMail)
                .accessibilityHint("Opens a new email")
            Divider().padding(.vertical, Space.sm)
            Button(role: .destructive, action: onRequestCatalogReset) {
                Text("Reset exercise catalog")
                    .foregroundStyle(Tint.danger)
                    .frame(maxWidth: .infinity, minHeight: Space.tapMin, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .accessibilityHint("Asks before removing custom exercises and edits")
        }
        .buttonStyle(.plain)
    }

    private func link(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(title)
                Spacer()
                Image(systemName: "arrow.up.right")
                    .foregroundStyle(Ink.tertiary)
                    .accessibilityHidden(true)
            }
            .frame(minHeight: Space.tapMin)
            .contentShape(Rectangle())
        }
    }
}
