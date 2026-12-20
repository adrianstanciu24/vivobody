//
//  CatalogPreparationView.swift
//  vivobody
//
//  Recovery is shown only if the background catalog transaction fails.
//

import SwiftUI
import VivoKit

struct CatalogPreparationView: View {
    let onRetry: () -> Void

    var body: some View {
        VStack(spacing: Space.xl) {
            Image(systemName: "exclamationmark.arrow.trianglehead.2.clockwise.rotate.90")
                .font(.system(size: 44, weight: .semibold))
                .foregroundStyle(Tint.primaryText)
                .accessibilityHidden(true)
            VStack(spacing: Space.sm) {
                Text("Exercise library unavailable")
                    .font(Typography.title)
                    .foregroundStyle(Ink.primary)
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)

                Text("Your workout data is safe. Try preparing the exercise library again.")
                    .font(Typography.body)
                    .foregroundStyle(Ink.secondary)
                    .multilineTextAlignment(.center)
            }

            Button("Try again", systemImage: "arrow.clockwise", action: onRetry)
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .frame(minHeight: 44)
                .accessibilityIdentifier("catalogPreparationRetryButton")
        }
        .padding(Space.xxl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .screenBackground()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("catalogPreparationStatus")
    }
}

#Preview("Catalog error") {
    CatalogPreparationView {}
}
