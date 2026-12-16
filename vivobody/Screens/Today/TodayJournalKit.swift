//
//  TodayJournalKit.swift
//  vivobody
//
//  The journal uses hairlines as section boundaries, leaving the page
//  itself as the surface for the workout data.
//

import SwiftUI
import VivoKit

struct JournalHeading: View {
    let title: String
    let trailing: String?
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Space.sm))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: Space.sm))
        VStack(alignment: .leading, spacing: Space.md) {
            Rectangle().fill(Ink.tertiary.opacity(0.48)).frame(height: 0.6)
                .accessibilityHidden(true)

            layout {
                Text(title)
                    .font(.system(.headline, weight: .medium))
                    .foregroundStyle(Ink.primary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                    .layoutPriority(1)
                if !typeSize.isAccessibilitySize {
                    Spacer(minLength: 0)
                }
                if let trailing {
                    Text(trailing)
                        .instrumentCaption()
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}
