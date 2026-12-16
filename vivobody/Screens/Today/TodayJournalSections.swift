//
//  TodayJournalSections.swift
//  vivobody
//
//  Today's consistency journal section. The root supplies archive-derived
//  values and navigation. Before the first archived workout the section keeps
//  its layout, with empty days.
//

import SwiftUI
import VivoKit

struct TodayConsistencySection<Destination: View>: View {
    let workoutDates: Set<Date>
    let prDates: Set<Date>
    let streakText: String?
    private let destination: Destination

    init(
        workoutDates: Set<Date>,
        prDates: Set<Date>,
        streakText: String?,
        @ViewBuilder destination: () -> Destination
    ) {
        self.workoutDates = workoutDates
        self.prDates = prDates
        self.streakText = streakText
        self.destination = destination()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.md) {
            JournalHeading(title: "Consistency", trailing: streakText)
            ConsistencyStrip(workoutDates: workoutDates, prDates: prDates)
            NavigationLink {
                destination
            } label: {
                HStack {
                    Spacer(minLength: 0)
                    Text("View detail")
                        .font(.system(.callout, weight: .medium))
                    Image(systemName: "arrow.up.right")
                        .foregroundStyle(Tint.primaryText)
                        .accessibilityHidden(true)
                }
                .foregroundStyle(Ink.primary)
                .frame(minHeight: Space.tapMin)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens your consistency details")
        }
    }
}

#Preview("Today placeholders") {
    NavigationStack {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.section) {
                TodayTemplatesLink(count: 0, showScheduleHint: true)
                TodayConsistencySection(workoutDates: [], prDates: [], streakText: nil) {
                    Text("Consistency")
                }
            }
            .padding(.horizontal, Space.gutter)
        }
        .screenBackground()
    }
    .preferredColorScheme(.dark)
}
