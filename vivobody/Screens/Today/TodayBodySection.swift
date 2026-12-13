//
//  TodayBodySection.swift
//  vivobody
//
//  Today's trained-body hero and its compact development legend. The section
//  receives rendered development input and one details action; it owns no
//  analytics lookup or presentation state.
//

import SwiftUI
import VivoKit

struct TodayBodySection: View {
    let height: CGFloat
    let state: MuscleDevelopment.State
    let warmth: Double
    let usesAccessibilityLayout: Bool
    let onShowDetails: () -> Void

    @ScaledMetric(relativeTo: .largeTitle) private var titleSize: CGFloat = 37

    var body: some View {
        VStack(spacing: 10) {
            HStack(alignment: .lastTextBaseline) {
                Text("Today")
                    .font(.system(size: titleSize, weight: .medium))
                    .tracking(-1.2)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                TimelineView(.everyMinute) { time in
                    Text(time.date, format: .dateTime.weekday(.abbreviated).day().month(.abbreviated))
                        .instrumentCaption()
                }
            }
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            Divider()
            LampMatrix(height: height, channels: state.nodeChannels, warmth: warmth, onShowDetails: onShowDetails)
            developmentLegend
        }
    }

    private var developmentLegend: some View {
        Button(action: onShowDetails) {
            VStack(spacing: Space.sm) {
                HStack(spacing: Space.sm) {
                    Text("Training development")
                        .instrumentCaption()
                    Spacer(minLength: 0)
                    Text("Details")
                        .font(.system(.footnote, weight: .medium))
                    Image(systemName: "arrow.up.right")
                        .font(.footnote)
                }
                .foregroundStyle(Ink.primary)

                DevelopmentScale(usesAccessibilityLayout: usesAccessibilityLayout)
            }
            .frame(maxWidth: .infinity, minHeight: Space.tapMin)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .accessibilityLabel(
            "Current training development legend. No history, low, building, consistent, and high"
        )
        .accessibilityHint("Opens muscle details")
    }
}
