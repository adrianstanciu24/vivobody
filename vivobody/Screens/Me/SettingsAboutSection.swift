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

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SettingsHeading(title: "About")
                .padding(.bottom, Space.sm)
            link("Privacy policy", action: onOpenPrivacyPolicy)
                .accessibilityHint("Opens in this app")
            link("Contact support", action: onComposeSupportMail)
                .accessibilityHint("Opens a new email")
            Text("VIVOBODY  \(SupportMail.appVersion)")
                .font(.footnote.monospaced())
                .foregroundStyle(Ink.secondary)
                .padding(.top, Space.md)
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
