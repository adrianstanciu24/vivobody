import SwiftData
import SwiftUI
import VivoKit

struct MeMilestonesSection: View {
    let events: [WorkoutMilestone]

    var body: some View {
        VStack(alignment: .leading, spacing: Space.sm) {
            if events.count > 3 {
                NavigationLink {
                    ScrollView {
                        LazyVStack {
                            ForEach(events) { event in
                                milestone(event)
                                Divider()
                            }
                        }
                        .padding(.horizontal, Space.gutter)
                    }
                    .navigationTitle("Milestones")
                    .screenBackground()
                } label: {
                    HStack {
                        MeHeading(title: "Milestones")
                        Spacer()
                        Image(systemName: "arrow.up.right").foregroundStyle(Tint.primaryText)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(minHeight: Space.tapMin)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Milestones, See all")
            } else {
                MeHeading(title: "Milestones")
            }
            ForEach(events.prefix(3)) { event in
                if event.id != events.first?.id {
                    Divider()
                }
                milestone(event)
            }
        }
    }

    private func milestone(_ event: WorkoutMilestone) -> some View {
        NavigationLink {
            MilestoneWorkout(id: event.id)
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: Space.xs) {
                    Text(event.date.formatted(date: .abbreviated, time: .omitted).uppercased())
                        .font(.caption.monospaced())
                        .foregroundStyle(Tint.primaryText)
                    Text(event.number == 1 ? "First workout" : "\(event.number.formatted()) workouts")
                        .font(Typography.title)
                }
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(Ink.secondary)
            }
            .lineLimit(nil)
            .fixedSize(horizontal: false, vertical: true)
            .frame(minHeight: 60)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("Opens this workout")
    }
}

private struct MilestoneWorkout: View {
    @Query private var sessions: [WorkoutSession]

    init(id: UUID) {
        _sessions = Query(filter: #Predicate<WorkoutSession> { $0.id == id })
    }

    var body: some View {
        if let session = sessions.first {
            SessionDetailScreen(session: session)
        } else {
            ContentUnavailableView("Workout unavailable", systemImage: "calendar")
        }
    }
}
