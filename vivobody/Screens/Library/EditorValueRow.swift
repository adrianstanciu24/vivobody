//
//  EditorValueRow.swift
//  vivobody
//
//  A panel legend above a bare scrubbing numeral, shared by
//  the exercise configuration sheet and the template exercise editor.
//

import SwiftUI
import VivoKit

/// The numeral is the control; the label just names what it sets.
struct EditorValueRow<Scrubber: View>: View {
    let label: String
    @ViewBuilder let scrubber: Scrubber

    var body: some View {
        VStack(alignment: .leading, spacing: Space.sm) {
            Text(label)
                .panelLegend()
                .accessibilityHidden(true)
            scrubber
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }
}
