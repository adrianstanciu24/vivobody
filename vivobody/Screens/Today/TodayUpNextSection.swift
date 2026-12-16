import SwiftUI
import VivoKit

struct TodayUpNextSection: View {
    let template: WorkoutTemplate
    let daysUntil: Int
    let appState: AppState

    var body: some View {
        VStack(alignment: .leading, spacing: Space.sm) {
            JournalHeading(title: "Up next", trailing: TodayUpNextPresentation.scheduleText(daysUntil: daysUntil))
            NavigationLink {
                TemplateDetailScreen(template: template, appState: appState)
            } label: {
                HStack(spacing: Space.md) {
                    Text(template.name)
                        .font(.system(.title3, design: .rounded, weight: .semibold))
                        .foregroundStyle(Ink.studio)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    Image(systemName: "arrow.up.right")
                        .foregroundStyle(Tint.primaryText)
                        .accessibilityHidden(true)
                }
                .frame(minHeight: Space.tapMin)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("todayUpNextPreview")
            .accessibilityHint("Opens this workout template")
        }
    }
}

struct TodayTemplatesLink: View {
    let count: Int
    let showScheduleHint: Bool

    var body: some View {
        HStack(spacing: Space.md) {
            Image(systemName: "square.stack")
                .font(.title2)
                .foregroundStyle(Tint.primaryText)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Space.xs) {
                Text("Routines")
                    .font(.system(.title3, design: .rounded, weight: .semibold))
                    .foregroundStyle(Ink.studio)
                if showScheduleHint {
                    Text("Plan your week or create a workout.")
                        .font(.subheadline)
                        .foregroundStyle(Ink.secondary)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            if count > 0 {
                Text(count.formatted())
                    .instrumentCaption()
            }
            Image(systemName: "arrow.up.right")
                .foregroundStyle(Tint.primaryText)
                .accessibilityHidden(true)
        }
        .frame(maxWidth: .infinity, minHeight: Space.tapMin, alignment: .leading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}
