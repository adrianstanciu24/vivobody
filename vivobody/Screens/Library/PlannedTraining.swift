//
//  PlannedTraining.swift
//  vivobody
//
//  Planned sets are counted by main group, separate from logged muscle credits.
//

import SwiftData
import SwiftUI
import VivoKit

private extension WorkoutTemplate {
    func occurrences(on weekday: Int?) -> Int {
        guard modelContext != nil else { return 0 }
        if let weekday {
            return isScheduled(on: weekday) ? 1 : 0
        }
        return Set(scheduledWeekdays).count
    }
}

struct PlannedTraining {
    private(set) var sets = 0
    private(set) var groups: [MuscleGroup: Int] = [:]
    private var contributions: [Muscle.Involvement.Contribution] = []

    init(templates: [WorkoutTemplate], weekday: Int?) {
        for template in templates {
            let repeats = template.occurrences(on: weekday)
            guard repeats > 0 else { continue }
            for exercise in template.exercises {
                add(exercise.group, count: exercise.effectiveSetCount * repeats, involvement: exercise.muscleInvolvement)
            }
        }
    }

    init(exercises: [ExerciseDraft]) {
        for exercise in exercises {
            add(exercise.group, count: exercise.isPerSet ? exercise.sets.count : exercise.plannedSets,
                involvement: Muscle.Involvement(snapshot: exercise.muscleInvolvementSnapshot))
        }
    }

    private mutating func add(_ group: MuscleGroup, count: Int, involvement: Muscle.Involvement) {
        guard count > 0 else { return }
        sets += count
        groups[group, default: 0] += count
        contributions.append(contentsOf: involvement.contributions)
    }

    var involvement: Muscle.Involvement {
        Muscle.Involvement(contributions: contributions)
    }
}

struct PlannedAnatomy: View {
    let training: PlannedTraining
    var expanded = false
    @State private var rear = false
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = expanded || typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: expanded ? Space.xxl : Space.md))
            : AnyLayout(HStackLayout(spacing: Space.md))
        layout {
            model
            VStack(alignment: .leading, spacing: expanded ? Space.lg : Space.sm) {
                Text("Sets by main group").instrumentCaption()
                ForEach(MuscleGroup.allCases.filter { training.groups[$0] != nil }, id: \.self) { group in
                    groupRow(group, count: training.groups[group] ?? 0)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var model: some View {
        let height: CGFloat = expanded ? 310 : 180
        let pose = ThermalFocus.Pose(angle: rear ? 2.94 : -0.2, y: 0.9, field: 30.6)
        return Button {
            rear.toggle()
        } label: {
            ZStack(alignment: .bottomTrailing) {
                RadialGradient(colors: [Ink.primary.opacity(0.16), .clear], center: .center, startRadius: 0, endRadius: height / 2)
                RotatableBodyModel(renderHeight: height, channels: training.involvement.anatomyNodeChannels,
                                   thermal: ThermalFocus(pose: pose, exerciseID: nil, history: false, pick: nil))
                    .allowsHitTesting(false)
                Image(systemName: "rotate.3d").foregroundStyle(Ink.secondary)
            }
            .frame(width: expanded ? nil : 128, height: height)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Planned muscle involvement, \(rear ? "back" : "front")")
        .accessibilityHint("Turns the body around")
        .accessibilityIdentifier("plannedAnatomy")
    }

    private func groupRow(_ group: MuscleGroup, count: Int) -> some View {
        VStack(spacing: 4) {
            HStack {
                Text(group.displayName)
                Spacer(minLength: Space.xs)
                Text(count.formatted()).monospacedDigit()
            }
            .font(.subheadline.weight(.medium))
            .foregroundStyle(Ink.studio)
            GeometryReader { proxy in
                Capsule().fill(Surface.edge).overlay(alignment: .leading) {
                    Capsule().fill(Tint.primary)
                        .frame(width: proxy.size.width * CGFloat(count) / CGFloat(training.groups.values.max() ?? 1))
                }
            }
            .frame(height: 3)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(group.displayName), \(CountLabel.string(count, "planned set"))")
    }
}

struct RoutineWeek: View {
    let templates: [WorkoutTemplate]
    @Binding var weekday: Int?
    @State private var showsMap = false
    @AppStorage(SettingsKey.defaultRestSeconds) private var rest = SettingsDefaults.defaultRestSeconds
    @Environment(\.dynamicTypeSize) private var typeSize

    private var title: String {
        weekday.map { Calendar.current.weekdaySymbols[$0 - 1] } ?? "Your week"
    }

    var body: some View {
        let totals = templates.reduce(into: (workouts: 0, sets: 0)) { total, template in
            let repeats = template.occurrences(on: weekday)
            guard repeats > 0 else { return }
            total.workouts += repeats
            total.sets += repeats * template.totalPlannedSets
        }
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Space.xs))
            : AnyLayout(HStackLayout(spacing: Space.sm))
        VStack(alignment: .leading, spacing: Space.xs) {
            layout {
                heading.frame(maxWidth: .infinity, alignment: .leading)
                if totals.sets > 0 {
                    Button { showsMap = true } label: {
                        HStack(spacing: Space.xs) {
                            Text("Muscle map")
                            Image(systemName: "arrow.up.right")
                        }
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Tint.primaryText)
                        .frame(minHeight: Space.tapMin)
                        .contentShape(Rectangle())
                    }
                    .accessibilityIdentifier("routineMuscleMap")
                }
            }
            if totals.workouts > 0 {
                layout {
                    metric("\(totals.workouts)", totals.workouts == 1 ? "Workout" : "Workouts")
                    metric("\(totals.sets)", totals.sets == 1 ? "Set" : "Sets")
                    if let minutes = TodayUpNextPresentation.estimatedMinutes(sets: totals.sets, defaultRestSeconds: rest) {
                        metric("~\(minutes)", "Minutes")
                            .accessibilityLabel("About \(minutes) minutes")
                    }
                }
                .padding(.top, Space.sm)
            } else {
                Text(weekday == nil ? "Open a workout to choose its training days." : "No workout scheduled for this day.")
            }
            WeekdayStrip { day in dayButton(day) }
                .padding(.top, Space.md)
        }
        .font(.subheadline)
        .foregroundStyle(Ink.secondary)
        .buttonStyle(.plain)
        .sheet(isPresented: $showsMap) {
            NavigationStack {
                ScrollView {
                    PlannedAnatomy(training: PlannedTraining(templates: templates, weekday: weekday), expanded: true)
                        .padding(Space.gutter)
                }
                .screenBackground()
                .navigationTitle("\(title) · Planned muscles")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { showsMap = false }
                    }
                }
            }
        }
    }

    private func metric(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            Text(value)
                .font(.title.weight(.semibold).monospacedDigit())
                .foregroundStyle(Ink.studio)
            Text(label).instrumentCaption()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var heading: some View {
        let text = Text(title)
            .font(.title.weight(.semibold))
            .foregroundStyle(Ink.studio)
        return Group {
            if weekday == nil {
                text.accessibilityAddTraits(.isHeader)
            } else {
                Button { weekday = nil } label: {
                    HStack(spacing: Space.sm) {
                        text
                        Image(systemName: "xmark.circle.fill").font(.title3)
                    }
                    .frame(minHeight: Space.tapMin)
                    .contentShape(Rectangle())
                }
                .accessibilityLabel("All days")
                .accessibilityValue(title)
            }
        }
    }

    private func dayButton(_ day: Int) -> some View {
        let count = templates.count { $0.occurrences(on: day) > 0 }
        let selected = weekday == day
        let today = Calendar.current.component(.weekday, from: .now) == day
        return Button {
            weekday = selected ? nil : day
            Haptics.selection()
        } label: {
            VStack(spacing: Space.sm) {
                Text(WeekdayLabels.short(day).uppercased())
                    .font(.system(.caption, design: .monospaced, weight: .semibold))
                    .foregroundStyle(selected ? Tint.onAccent : today ? Tint.primaryText : Ink.secondary)
                Rectangle()
                    .fill(selected ? Tint.onAccent : count > 0 ? Tint.primary : Surface.edge)
                    .frame(width: 26, height: 3)
            }
            .frame(minWidth: Space.tapMin, maxWidth: .infinity, minHeight: 56)
            .background(selected ? Tint.primary : .clear, in: Capsule())
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Calendar.current.weekdaySymbols[day - 1])
        .accessibilityValue(CountLabel.string(count, "workout"))
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("routineWeekday\(day)")
    }
}

struct WeekdayStrip<Day: View>: View {
    @ViewBuilder let day: (Int) -> Day

    var body: some View {
        ViewThatFits(in: .horizontal) {
            days
            ScrollView(.horizontal) { days }.scrollIndicators(.hidden)
        }
    }

    private var days: some View {
        HStack(spacing: 2) {
            ForEach(WeekdayLabels.ordered(), id: \.self) { weekday in
                day(weekday)
            }
        }
    }
}
