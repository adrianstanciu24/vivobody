//
//  HistoryWorkoutSheet.swift
//  vivobody
//
//  Retrospective logging must never start a live workout or store unfinished drafts.
//

import SwiftUI
import VivoKit

struct HistoryWorkoutSheet: View {
    let controller: WorkoutSessionController
    let session: WorkoutSession?
    let onSaved: (WorkoutSession) -> Void
    private let initialStart: Date
    private let initialDuration: Int

    @Environment(\.dismiss) private var dismiss
    @AppStorage(SettingsKey.weightUnit) private var unitRaw = SettingsDefaults.weightUnit
    @State private var start: Date
    @State private var minutes: String
    @State private var seconds: Int
    @State private var name = ""
    @State private var drafts: [ManualExercise] = []
    @State private var picking = false
    @State private var editingSet: WorkoutSet?
    @State private var confirmingDiscard = false
    @State private var saveError: SaveErrorBox?

    init(controller: WorkoutSessionController, day: Date, session: WorkoutSession? = nil,
         onSaved: @escaping (WorkoutSession) -> Void)
    {
        self.controller = controller
        self.session = session
        self.onSaved = onSaved
        let calendar = Calendar.current
        let now = Date.now
        let finish = calendar.date(bySettingHour: calendar.component(.hour, from: now),
                                   minute: calendar.component(.minute, from: now), second: 0, of: day) ?? now
        let start = session?.startedAt ?? min(now, finish).addingTimeInterval(-3600)
        let duration = max(1, Int(session?.duration ?? 3600))
        initialStart = start
        initialDuration = duration
        _start = State(initialValue: start)
        _minutes = State(initialValue: String(duration / 60))
        _seconds = State(initialValue: duration % 60)
    }

    private var duration: Int? {
        guard let value = Int(minutes), (0 ... 525_600).contains(value) else { return nil }
        return value * 60 + seconds
    }

    private var changed: Bool {
        start != initialStart || duration != initialDuration || !drafts.isEmpty || !name.isEmpty
    }

    var body: some View {
        NavigationStack {
            List {
                masthead
                    .listRowInsets(EdgeInsets())
                timing
                    .listRowInsets(EdgeInsets(top: 0, leading: Space.gutter, bottom: 0, trailing: Space.gutter))
                if session == nil {
                    ForEach(drafts) { draft in
                        exerciseSection(draft)
                    }
                    addExercise
                        .listRowInsets(EdgeInsets(top: Space.lg, leading: Space.gutter, bottom: Space.xl, trailing: Space.gutter))
                }
            }
            .listStyle(.plain)
            .listRowSpacing(0)
            .scrollContentBackground(.hidden)
            .background(Surface.instrument)
            .scrollDismissesKeyboard(.interactively)
            .toolbar(.hidden, for: .navigationBar)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                saveButton
            }
            .confirmationDialog("Discard changes?", isPresented: $confirmingDiscard, titleVisibility: .visible) {
                Button("Discard changes", role: .destructive) { dismiss() }
                Button("Keep editing", role: .cancel) {}
            }
            .sheet(isPresented: $picking) {
                ExercisePickerSheet(purpose: .addToHistory) { item in
                    drafts.append(ManualExercise(item: item))
                }
            }
            .sheet(item: $editingSet) { set in
                EditSetSheet(set: set)
            }
            .saveErrorAlert($saveError)
        }
        .interactiveDismissDisabled(changed)
    }

    private var masthead: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Button {
                    if changed {
                        confirmingDiscard = true
                    } else {
                        dismiss()
                    }
                } label: {
                    Image(systemName: "xmark").font(.headline)
                        .frame(width: Space.tapMin, height: Space.tapMin)
                        .background(.black.opacity(0.12), in: Circle())
                }
                .accessibilityLabel("Cancel")
                Spacer()
                Text(start.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).year()).uppercased())
                    .font(.footnote.monospaced().bold())
            }
            .padding(.top, Space.md)
            .padding(.horizontal, Space.gutter)
            HStack(alignment: .bottom, spacing: 0) {
                Text(session == nil ? "LOG" : "EDIT")
                    .font(.system(size: 76, weight: .bold))
                    .tracking(-5)
                    .fixedSize()
                Spacer()
                LogPrintTrace()
                    .frame(maxWidth: 215, maxHeight: 56)
                    .padding(.bottom, 14)
                    .accessibilityHidden(true)
            }
            .frame(height: 76)
            .padding(.horizontal, Space.gutter)
            Text(session == nil ? "WORKOUT" : "TIMING")
                .font(.system(size: 94, weight: .bold))
                .tracking(-3.8)
                .lineLimit(1)
                .minimumScaleFactor(0.35)
                .padding(.horizontal, Space.gutter)
                .padding(.top, -14)
                .padding(.bottom, Space.sm)
                .accessibilityAddTraits(.isHeader)
        }
        .foregroundStyle(.black)
        .buttonStyle(.plain)
        .background {
            VStack(spacing: 0) {
                ForEach([0xF28117, 0xED7110, 0xE65A03, 0xDF4702, 0xD93D01], id: \.self) { rgb in
                    Color(red: Double(rgb >> 16) / 255, green: Double((rgb >> 8) & 255) / 255,
                          blue: Double(rgb & 255) / 255)
                }
            }
            PrintGrain()
        }
        .listRowSeparator(.hidden)
        .listRowBackground(Surface.instrument)
    }

    private var timing: some View {
        VStack(alignment: .leading, spacing: Space.sm) {
            if session == nil {
                TextField("Workout name", text: $name, prompt: Text("Workout name (optional)").foregroundColor(Ink.secondary))
                    .font(.system(.title2, design: .rounded, weight: .semibold))
                    .frame(minHeight: 54)
                    .accessibilityLabel("Workout name")
                Divider()
            }
            DatePicker(selection: $start, in: ...Date.now) {
                legend("Started")
            }
            .frame(minHeight: 52)
            Divider()
            legend("Duration").padding(.top, Space.sm)
            HStack(alignment: .center, spacing: Space.xs) {
                TextField("0", text: $minutes)
                    .keyboardType(.numberPad)
                    .font(.system(size: 61, weight: .medium, design: .rounded))
                    .monospacedDigit()
                    .minimumScaleFactor(0.4)
                    .frame(maxWidth: CGFloat(max(2, minutes.count)) * 39)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityLabel("Duration in minutes")
                Text("min").font(.callout.monospaced()).foregroundStyle(Ink.secondary)
                Spacer(minLength: 0)
                Stepper("Minutes", value: Binding(
                    get: { Int(minutes) ?? 0 },
                    set: { minutes = String($0) }
                ), in: 0 ... 525_600)
                    .labelsHidden()
                    .accessibilityLabel("Adjust minutes")
                    .accessibilityIdentifier("durationMinutesStepper")
                    .frame(minHeight: Space.tapMin)
                Menu {
                    Picker("Seconds", selection: $seconds) {
                        ForEach(0 ..< 60, id: \.self) { Text("\($0)").tag($0) }
                    }
                } label: {
                    HStack(spacing: 3) {
                        Text(String(format: "%02ds", seconds))
                        Image(systemName: "chevron.down").font(.caption2)
                    }
                    .font(.body.monospaced())
                    .frame(minWidth: 66, minHeight: Space.tapMin)
                }
                .accessibilityLabel("Seconds")
                .accessibilityValue("\(seconds)")
            }
            Divider()
            if let duration, duration > 0 {
                let finish = start.addingTimeInterval(Double(duration))
                LabeledContent {
                    Text(finish.formatted(date: .abbreviated, time: .shortened)).monospacedDigit()
                } label: {
                    legend("Finished")
                }
                .frame(minHeight: Space.tapMin)
                if finish > .now {
                    Text("Choose a workout that has already finished.").foregroundStyle(Tint.danger)
                }
            } else {
                Text("Enter a positive duration.").foregroundStyle(Tint.danger)
            }
        }
        .padding(.top, Space.sm)
        .listRowBackground(Surface.instrument)
        .listRowSeparator(.hidden)
    }

    private func legend(_ title: String) -> some View {
        Text(title.uppercased())
            .font(.footnote.monospaced().weight(.medium))
            .tracking(1)
            .foregroundStyle(Ink.secondary)
            .accessibilityLabel(title)
    }

    private var addExercise: some View {
        VStack(alignment: .leading, spacing: Space.md) {
            Button { picking = true } label: {
                HStack {
                    Text("Add exercise")
                    Spacer()
                    Image(systemName: "plus")
                }
                .font(.system(.title3, design: .rounded, weight: .bold))
                .padding(.horizontal, Space.gutter)
                .frame(minHeight: 62)
                .foregroundStyle(.black)
                .background(Ink.studio, in: RoundedRectangle(cornerRadius: 12))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("manualAddExercise")
            Text("Tap a set to edit it. All listed sets are saved as completed.")
                .font(.subheadline)
                .foregroundStyle(Ink.secondary)
        }
        .listRowBackground(Surface.instrument)
        .listRowSeparator(.hidden)
    }

    private var saveButton: some View {
        Button(action: save) {
            HStack {
                Text(session == nil ? "Save workout" : "Save changes")
                Spacer()
                Image(systemName: "checkmark")
            }
            .font(.headline)
            .padding(.horizontal, Space.gutter)
            .frame(minHeight: 60)
            .foregroundStyle(canSave ? Color.black : Ink.studio)
            .background(canSave ? Tint.primary : Surface.cardTintBright, in: RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
        .disabled(!canSave)
        .accessibilityIdentifier("historySaveWorkout")
        .padding(.horizontal, Space.gutter)
        .padding(.vertical, Space.sm)
        .background(Surface.instrument)
    }

    private var canSave: Bool {
        controller.canEditArchivedWorkout && (session == nil ? !drafts.isEmpty : changed)
            && (duration ?? 0) > 0 && start.addingTimeInterval(Double(duration ?? 0)) <= .now
    }

    private func exerciseSection(_ draft: ManualExercise) -> some View {
        let exercise = draft.exercise
        let unit = WeightUnit(rawValue: unitRaw) ?? .lb
        return Group {
            Text(exercise.name.uppercased())
                .font(.system(.title2, design: .rounded, weight: .bold))
                .tracking(-0.7)
                .foregroundStyle(Ink.studio)
                .padding(.top, Space.lg)
                .accessibilityAddTraits(.isHeader)
            ForEach(exercise.orderedSets) { set in
                Button { editingSet = set } label: {
                    HStack {
                        legend("Set \(set.sortOrder + 1)")
                        Spacer()
                        Text(SetSpecFormatter.format(weight: exercise.trackedWeight(set.weight), reps: set.reps,
                                                     duration: set.duration, trackingMode: exercise.trackingMode,
                                                     loadMode: exercise.loadMode, unit: unit, includeUnit: true))
                            .font(.system(.title3, design: .rounded, weight: .semibold))
                        if set.rirLogged {
                            Text("RIR \(RIRSelector.displayLabel(set.repsInReserve))")
                        }
                        Image(systemName: "chevron.right").foregroundStyle(Ink.secondary)
                    }
                    .frame(minHeight: Space.tapMin)
                    .contentShape(Rectangle())
                }
                .foregroundStyle(Ink.primary)
                .accessibilityIdentifier("manualWorkoutSet")
                .swipeActions {
                    Button("Delete", role: .destructive) {
                        if exercise.sets.count == 1 {
                            drafts.removeAll { $0.id == draft.id }
                        } else {
                            exercise.sets.removeAll { $0.id == set.id }
                            for (index, remaining) in exercise.orderedSets.enumerated() {
                                remaining.sortOrder = index
                            }
                        }
                    }
                }
            }
            Button("Add set", systemImage: "plus") { draft.addSet() }
                .frame(minHeight: Space.tapMin)
                .foregroundStyle(Tint.primaryText)
        }
        .listRowInsets(EdgeInsets(top: 0, leading: Space.gutter, bottom: 0, trailing: Space.gutter))
        .listRowBackground(Surface.instrument)
        .listRowSeparatorTint(Ink.secondary.opacity(0.25))
    }

    private func save() {
        guard let duration else { return }
        do {
            let result = try controller.saveHistoryWorkout(
                session, startedAt: start, completedAt: start.addingTimeInterval(Double(duration)), name: name,
                exercises: drafts.enumerated().map { $0.element.snapshot(order: $0.offset) }
            )
            onSaved(result)
            dismiss()
        } catch {
            saveError = SaveErrorBox(error, situation: .workout)
        }
    }
}

private struct ManualExercise: Identifiable {
    let item: ExerciseCatalogItem
    let exercise: Exercise
    var id: UUID {
        exercise.id
    }

    init(item: ExerciseCatalogItem) {
        self.item = item
        exercise = Exercise.replacement(from: item, history: nil, requestedSetCount: 1, sortOrder: 0)
        exercise.sets.first?.exercise = exercise
    }

    func addSet() {
        guard let last = exercise.orderedSets.last else { return }
        let set = WorkoutSet(weight: last.weight, reps: last.reps, duration: last.duration, sortOrder: exercise.sets.count)
        exercise.sets.append(set)
        set.exercise = exercise
    }

    /// Insert a separate graph so a rolled-back save never invalidates the editor's draft.
    func snapshot(order: Int) -> Exercise {
        let result = Exercise.replacement(from: item, history: nil, requestedSetCount: exercise.sets.count, sortOrder: order)
        for (source, target) in zip(exercise.orderedSets, result.orderedSets) {
            target.weight = source.weight
            target.reps = source.reps
            target.duration = source.duration
            target.rirLogged = source.rirLogged
            target.repsInReserve = source.repsInReserve
            target.isCompleted = true
        }
        return result
    }
}

private struct LogPrintTrace: View {
    var body: some View {
        Canvas { context, size in
            let bars = 47
            for i in 0 ..< bars {
                let x = CGFloat(i) / CGFloat(bars)
                let envelope = exp(-pow((x - 0.58) * 4.5, 2))
                let height = 3 + (size.height - 3) * envelope * (0.2 + 0.8 * abs(sin(x * 41)))
                let rect = CGRect(x: x * size.width, y: (size.height - height) / 2,
                                  width: max(1, size.width / CGFloat(bars) * 0.72), height: height)
                context.fill(Path(rect), with: .color(.black))
            }
        }
    }
}
