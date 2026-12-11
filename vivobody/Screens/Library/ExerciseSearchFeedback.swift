//
//  ExerciseSearchFeedback.swift
//  vivobody
//
//  Shared search feedback for Library and exercise pickers. The note
//  above the results names a typo-corrected query, or says the results
//  are closest matches, so neither change is silent. The hidden-matches card says when the selected filters
//  hide every match and offers one action that clears them. It is a
//  compact card below the filters, not a centered empty state, because
//  at large text sizes the keyboard would cover a centered button.
//

import SwiftUI
import VivoKit

struct ExerciseSearchNote: View {
    let text: String

    var body: some View {
        Text(text)
            .font(Typography.caption)
            .foregroundStyle(Ink.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Space.xs)
            .padding(.bottom, Space.sm)
            .accessibilityIdentifier("exerciseSearchCorrection")
    }
}

struct ExerciseSearchHiddenMatchesState: View {
    let filter: ExerciseCatalogFilter
    let matchCount: Int
    let onClearFilters: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Space.md) {
            Text("No matches in \(filter.summary)")
                .font(Typography.sectionHeading)
                .foregroundStyle(Ink.primary)
                .fixedSize(horizontal: false, vertical: true)
            Button {
                Haptics.selection()
                onClearFilters()
            } label: {
                Text(matchCount == 1 ? "Clear Filters and Show 1 Match" : "Clear Filters and Show \(matchCount) Matches")
            }
            .primaryButtonStyle(compact: true)
        }
        .padding(Space.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentCard()
    }
}
