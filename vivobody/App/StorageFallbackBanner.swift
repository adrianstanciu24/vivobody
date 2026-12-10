//
//  StorageFallbackBanner.swift
//  vivobody
//
//  Shown when the on-disk store couldn't be opened and the app is
//  running in-memory. The user needs to know nothing is being saved.
//

import SwiftUI
import VivoKit

struct StorageFallbackBanner: View {
    var body: some View {
        HStack(spacing: Space.sm) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(Tint.danger)
            Text("Your data couldn't be opened. Nothing is being saved.")
                .font(Typography.caption)
                .foregroundStyle(Ink.primary)
        }
        .padding(.horizontal, Space.lg)
        .padding(.vertical, Space.sm)
        .frame(maxWidth: .infinity)
        .background(Tint.danger.opacity(0.12))
        .padding(.top, 4)
    }
}
