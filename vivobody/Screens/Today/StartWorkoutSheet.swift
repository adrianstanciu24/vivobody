//
//  StartWorkoutSheet.swift
//  vivobody
//
//  The single chooser for beginning a workout from Today. The pinned
//  Start Workout action always presents it, keeping the body-model hero
//  free of competing controls.
//
//  One prominent action reflects the most relevant start path: today's
//  scheduled plan first, otherwise Repeat Last, otherwise Start Fresh.
//  Fresh, repeat, and remaining saved templates sit below as one neutral
//  list. The featured scheduled template is never listed twice.
//
//  The sheet never starts the workout directly: it reports the chosen
//  intent to the caller and dismisses itself. WorkoutStartFlow runs the
//  intent in the sheet's onDismiss, so the focused ActiveWorkoutScreen
//  only presents after this sheet is fully gone — avoiding a
//  sheet-over-sheet presentation conflict.
//

import SwiftData
import SwiftUI
import VivoKit

/// What the user picked in the start sheet. The caller maps these to
/// the matching AppState lifecycle calls.
enum StartIntent {
    case repeatLast
    case fresh
    case template(WorkoutTemplate)
}

struct StartWorkoutSheet: View {
    /// The most recent archived session, if any — drives the Repeat
    /// CTA and its plan summary.
    let lastSession: WorkoutSession?

    /// Saved templates, pre-sorted most-recently-used first.
    let templates: [WorkoutTemplate]

    /// Today's schedule-driven recommendation, when one is due. It becomes
    /// the sheet's prominent action and is removed from the alternate list.
    let scheduledTemplate: WorkoutTemplate?

    /// Reports the chosen start path back to the caller. The caller is
    /// expected to defer the actual start until this sheet dismisses.
    let onSelect: (StartIntent) -> Void

    init(
        lastSession: WorkoutSession?,
        templates: [WorkoutTemplate],
        scheduledTemplate: WorkoutTemplate? = nil,
        onSelect: @escaping (StartIntent) -> Void
    ) {
        self.lastSession = lastSession
        self.templates = templates
        self.scheduledTemplate = scheduledTemplate
        self.onSelect = onSelect
    }

    @Environment(\.dismiss) private var dismiss

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let routines = alternateTemplates
        VStack(spacing: 0) {
            HStack {
                Text("START WORKOUT")
                    .font(.system(.title2, weight: .bold))
                    .tracking(-0.8)
                    .accessibilityLabel("Start workout")
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Button("Cancel", systemImage: "xmark", role: .cancel) {
                    dismiss()
                }
                .labelStyle(.iconOnly)
                .buttonStyle(.glass)
                .buttonBorderShape(.circle)
                .controlSize(.large)
                .accessibilityInputLabels(["Close", "Cancel"])
            }
            .padding(.horizontal, Space.gutter)
            .padding(.vertical, Space.md)

            ScrollView {
                VStack(alignment: .leading, spacing: Space.xl) {
                    featuredStart

                    if scheduledTemplate != nil || lastSession != nil {
                        VStack(spacing: 0) {
                            Divider()
                            if scheduledTemplate != nil, lastSession != nil {
                                startRow("Repeat last workout", icon: "arrow.counterclockwise") {
                                    select(.repeatLast)
                                }
                                .accessibilityHint("Starts a workout matching your last workout")
                            }
                            startRow("Start fresh", icon: "plus") {
                                select(.fresh)
                            }
                            .accessibilityHint("Opens the exercise picker for a fresh workout")
                            .accessibilityInputLabels(["Start fresh", "Fresh", "New workout"])
                        }
                    }

                    if !routines.isEmpty {
                        VStack(spacing: 0) {
                            HStack {
                                Text("Saved routines")
                                Spacer()
                                Text(routines.count, format: .number.precision(.integerLength(2...)))
                            }
                            .instrumentCaption()
                            .accessibilityElement(children: .combine)
                            .accessibilityAddTraits(.isHeader)
                            .padding(.bottom, Space.sm)

                            ForEach(routines, id: \.id) { template in
                                let summary = templateSubtitle(template)
                                startRow(template.name, subtitle: summary) {
                                    select(.template(template))
                                }
                                .accessibilityLabel("Start \(template.name)")
                                .accessibilityValue(summary)
                                .accessibilityHint("Starts this workout now")
                            }
                        }
                    }
                }
                .padding(.top, Space.sm)
                .padding(.bottom, Space.xxl)
            }
            .contentMargins(.horizontal, Space.gutter, for: .scrollContent)
            .scrollBounceBehavior(.basedOnSize, axes: .vertical)
        }
        .foregroundStyle(Ink.training)
        .presentationBackground(Surface.instrument)
        .presentationDetents(typeSize.isAccessibilitySize ? [.large] : [.medium, .large])
        .presentationDragIndicator(.visible)
    }

    @ViewBuilder
    private var featuredStart: some View {
        if let scheduledTemplate {
            heading("Today's routine", title: scheduledTemplate.name, summary: templateSubtitle(scheduledTemplate))
            PrimaryActionButton(
                instrument: true,
                title: "Start workout",
                accent: Ink.studio,
                inputLabels: ["Start workout", "Start today's workout", "Start scheduled workout"]
            ) {
                select(.template(scheduledTemplate))
            }
            .accessibilityLabel("Start today's workout, \(scheduledTemplate.name)")
            .accessibilityHint("Starts the workout scheduled for today")
            .accessibilityIdentifier("scheduledWorkoutStartButton")
        } else if let lastSession {
            heading("Last workout", title: lastSession.routineName ?? lastSession.distinctMuscleGroupsInOrder.workoutTitle,
                    summary: CountLabel.string(lastSession.orderedExercises.count, "exercise"))
            PrimaryActionButton(
                instrument: true,
                title: "Repeat workout",
                accent: Ink.studio,
                inputLabels: ["Repeat workout", "Repeat last workout", "Repeat", "Repeat last"]
            ) {
                select(.repeatLast)
            }
            .accessibilityLabel("Repeat last workout")
            .accessibilityHint("Starts a workout matching your last workout")
        } else {
            heading("New workout", title: "Start fresh")
            PrimaryActionButton(
                instrument: true,
                title: "Choose exercises",
                accent: Ink.studio,
                inputLabels: ["Choose exercises", "Start fresh", "Fresh", "New workout"]
            ) {
                select(.fresh)
            }
            .accessibilityHint("Opens the exercise picker for a fresh workout")
        }
    }

    private func heading(_ caption: String, title: String, summary: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            Text(caption).instrumentCaption()
            Text(title)
                .font(.system(.largeTitle, weight: .semibold))
                .tracking(-1.2)
                .accessibilityAddTraits(.isHeader)
            if let summary {
                Text(summary).instrumentCaption()
            }
        }
    }

    private func startRow(
        _ title: String,
        icon: String? = nil,
        subtitle: String? = nil,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            Haptics.soft()
            action()
        } label: {
            HStack(spacing: Space.md) {
                if let icon {
                    Image(systemName: icon)
                        .frame(width: Space.xl)
                        .accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: Space.xs) {
                    Text(title)
                        .font(.system(.headline, weight: .medium))
                        .tracking(-0.3)
                    if let subtitle {
                        Text(subtitle).instrumentCaption()
                    }
                }
                Spacer(minLength: Space.sm)
                Image(systemName: "arrow.right")
                    .foregroundStyle(Ink.secondary)
                    .accessibilityHidden(true)
            }
            .multilineTextAlignment(.leading)
            .padding(.vertical, Space.md)
            .frame(minHeight: Space.rowMin)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .overlay(alignment: .bottom) { Divider() }
    }

    private var alternateTemplates: [WorkoutTemplate] {
        guard let scheduledTemplate else { return templates }
        return templates.filter { $0.id != scheduledTemplate.id }
    }

    /// Reports the pick to the caller, then dismisses. The caller
    /// performs the actual start once this sheet is gone.
    private func select(_ intent: StartIntent) {
        onSelect(intent)
        dismiss()
    }

    private func templateSubtitle(_ template: WorkoutTemplate) -> String {
        let count = template.orderedExercises.count
        let base = "\(CountLabel.string(count, "exercise")) · \(CountLabel.string(template.totalPlannedSets, "set"))"
        let groups = template.muscleGroups.prefix(3).map(\.displayName).joined(separator: " · ")
        return groups.isEmpty ? base : "\(base) · \(groups)"
    }
}

private func sampleTemplates() -> [WorkoutTemplate] {
    let three = WorkoutTemplate(name: "Test 3", exercises: [
        TemplateExercise(name: "Barbell Bench Press", group: .chest, plannedWeight: 135, sortOrder: 0),
        TemplateExercise(name: "Barbell Bent-Over Row", group: .back, plannedWeight: 95, sortOrder: 1),
        TemplateExercise(name: "Dumbbell Shoulder Press", group: .shoulders, plannedWeight: 65, sortOrder: 2),
    ])
    let two = WorkoutTemplate(name: "Test", exercises: [
        TemplateExercise(name: "Incline Dumbbell Bench Press", group: .chest, plannedWeight: 95, sortOrder: 0),
        TemplateExercise(name: "Lat Pulldown", group: .back, plannedWeight: 110, sortOrder: 1),
    ])
    return [three, two]
}

#Preview("Repeat + templates") {
    StartWorkoutSheet(lastSession: WorkoutSession(), templates: sampleTemplates()) { _ in }
        .preferredColorScheme(.dark)
}

#Preview("No last session") {
    StartWorkoutSheet(lastSession: nil, templates: sampleTemplates()) { _ in }
        .preferredColorScheme(.dark)
}

#Preview("Today's plan") {
    let templates = sampleTemplates()
    StartWorkoutSheet(
        lastSession: WorkoutSession(),
        templates: templates,
        scheduledTemplate: templates.first
    ) { _ in }
        .preferredColorScheme(.dark)
}
