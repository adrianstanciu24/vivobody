//
//  TemplateEditorScreen.swift
//  vivobody
//
//  The same composition form supports explicit saves and write-through editing.
//

import SwiftData
import SwiftUI
import VivoKit

struct TemplateEditorScreen: View {
    let target: TemplateEditorTarget
    var onSaved: ((WorkoutTemplate) -> Void)? = nil

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @State private var draft: TemplateDraft
    /// Hydrating mints new exercise IDs, so this must be the same value
    /// the draft started from rather than a fresh hydration.
    @State private var initialDraft: TemplateDraft
    @State private var saveError: SaveErrorBox? = nil

    init(target: TemplateEditorTarget, initialDay: Int? = nil, onSaved: ((WorkoutTemplate) -> Void)? = nil) {
        self.target = target
        self.onSaved = onSaved
        let draft = switch target {
        case .new: TemplateDraft(scheduledWeekdays: initialDay.map { [$0] } ?? [])
        case let .edit(existing): TemplateDraft(editing: existing)
        }
        _draft = State(wrappedValue: draft)
        _initialDraft = State(wrappedValue: draft)
    }

    var body: some View {
        NavigationStack {
            TemplateEditorForm(draft: $draft, focusesNameOnAppear: isNewMode)
                .composerToolbar(title: isNewMode ? "New workout" : "Edit workout",
                                 hasChanges: hasChanges, canSave: draft.canSave,
                                 onDiscard: { dismiss() }, onSave: save)
                .saveErrorAlert($saveError)
        }
        .interactiveDismissDisabled(hasChanges)
    }

    private var hasChanges: Bool {
        draft != initialDraft
    }

    private var isNewMode: Bool {
        if case .new = target {
            return true
        }
        return false
    }

    private func save() {
        guard draft.canSave else { return }
        let template: WorkoutTemplate
        do {
            template = try TemplateMutationBoundary(context: modelContext).save(draft, target: target)
        } catch {
            saveError = SaveErrorBox(error, situation: .template)
            return
        }
        Haptics.soft()
        onSaved?(template)
        dismiss()
    }
}

/// The editor body shared by the sheet and the live detail. It edits only
/// the bound draft; the host owns persistence.
struct TemplateEditorForm: View {
    @Binding var draft: TemplateDraft
    let focusesNameOnAppear: Bool
    var preview = false
    @AppStorage(SettingsKey.defaultRestSeconds) private var rest = SettingsDefaults.defaultRestSeconds

    @Environment(\.sessionAnalytics) private var sessionAnalytics
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @AppStorage(SettingsKey.weightUnit)
    private var unitRaw: String = SettingsDefaults.weightUnit

    private var unit: WeightUnit {
        WeightUnit(rawValue: unitRaw) ?? .lb
    }

    /// A catalog pick captured from the picker, held until the picker
    /// finishes dismissing so the configure sheet can present cleanly
    /// (sequential-sheet pattern — never two sheets at once).
    @State private var pendingPick: ExerciseCatalogItem? = nil

    @State private var showPicker: Bool = false
    @State private var configureTarget: ConfigureExerciseTarget? = nil
    @State private var setTarget: ExerciseDraft?
    @State private var replacingID: UUID?
    @State private var isEditing: Bool = false

    /// Auto-focus the name field on a new template — first action is
    /// always "name the thing." Skipped on edit so we don't shove the
    /// keyboard over existing content.
    @FocusState private var nameFieldFocused: Bool

    var body: some View {
        Group {
            if isEditing {
                editList
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: Space.lg) {
                        nameField
                        scheduleSection
                        exercisesSection
                        addExerciseButton
                        if !draft.exercises.isEmpty {
                            composition
                        }
                    }
                    .padding(.top, Space.md)
                    .padding(.bottom, Space.xxl)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .contentMargins(.horizontal, Space.gutter, for: .scrollContent)
                .scrollBounceBehavior(.basedOnSize, axes: .vertical)
                .scrollDismissesKeyboard(.interactively)
            }
        }
        .screenBackground()
        .sheet(isPresented: $showPicker, onDismiss: presentConfigureForPendingPick) {
            ExercisePickerSheet(
                purpose: .addToTemplate,
                onPick: { item in
                    pendingPick = item
                    showPicker = false
                }
            )
        }
        .sheet(item: $configureTarget) { cfg in
            ConfigureExerciseSheet(target: cfg, history: history(for: cfg)) { updated in
                applyConfigured(updated)
            }
        }
        .onAppear {
            _ = sessionAnalytics?.resolvedExerciseHistory(in: modelContext)
            if focusesNameOnAppear {
                nameFieldFocused = true
            }
        }
        .onChange(of: draft.exercises.isEmpty) { _, isEmpty in
            if isEmpty {
                isEditing = false
            }
        }
        .sheet(item: $setTarget) { exercise in
            TemplateExerciseEditorScreen(exercise: exercise, history: sessionAnalytics?.exerciseHistorySummaries[exercise.historyKey], onCommit: applyConfigured)
        }
    }

    private func history(for target: ConfigureExerciseTarget) -> ExerciseHistorySummary? {
        switch target {
        case let .adding(item): sessionAnalytics?.exerciseHistorySummaries[item.historyKey]
        case let .editing(draft): sessionAnalytics?.exerciseHistorySummaries[draft.historyKey]
        }
    }

    // MARK: - Name

    private var nameField: some View {
        VStack(alignment: .leading, spacing: Space.sm) {
            Text("Workout name")
                .panelLegend()
                .accessibilityHidden(true)

            TextField("", text: $draft.name, prompt: Text("Push Day A")
                .foregroundStyle(Ink.tertiary))
                .font(.system(.largeTitle, weight: .semibold))
                .foregroundStyle(Ink.primary)
                .textInputAutocapitalization(.words)
                .focused($nameFieldFocused)
                .submitLabel(.done)
                .onSubmit { nameFieldFocused = false }
                .frame(minHeight: Space.tapMin)
                .accessibilityLabel("Name")

            Rectangle()
                .fill(Surface.edge)
                .frame(height: 1)
                .accessibilityHidden(true)
        }
    }

    // MARK: - Schedule

    /// Weekday picker — pin the template to the days it should surface
    /// on Today's "Up next" card. Optional; empty means unscheduled.
    private var scheduleSection: some View {
        VStack(alignment: .leading, spacing: Space.sm) {
            HStack {
                Text("Schedule")
                Spacer()
                let days = draft.scheduledWeekdays.count
                Text(days == 0 ? "Optional" : "\(days)× week")
                    .accessibilityLabel(days == 0 ? "Optional" : "\(days) times per week")
            }
            .panelLegend()

            WeekdayStrip { weekday in weekdayChip(weekday) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func weekdayChip(_ weekday: Int) -> some View {
        let isOn = draft.scheduledWeekdays.contains(weekday)
        return Button {
            toggleScheduleDay(weekday)
        } label: {
            Text(WeekdayLabels.veryShort(weekday))
                .font(Typography.sectionHeading)
                .foregroundStyle(isOn ? Tint.onAccent : Ink.secondary)
                .frame(minWidth: Space.tapMin, maxWidth: .infinity, minHeight: Space.tapMin)
                .background(
                    Capsule(style: .continuous)
                        .fill(isOn ? Tint.primary : Surface.cardTint)
                        .accessibilityHidden(true)
                )
                .contentShape(Capsule(style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Calendar.current.weekdaySymbols[weekday - 1])
        .accessibilityValue(isOn ? "Scheduled" : "Not scheduled")
        .accessibilityHint("Toggles scheduling the template on this weekday")
    }

    private func toggleScheduleDay(_ weekday: Int) {
        if let idx = draft.scheduledWeekdays.firstIndex(of: weekday) {
            draft.scheduledWeekdays.remove(at: idx)
        } else {
            draft.scheduledWeekdays.append(weekday)
            draft.scheduledWeekdays.sort()
        }
        Haptics.selection()
    }

    // MARK: - Exercises

    private var composition: some View {
        let training = PlannedTraining(exercises: draft.exercises)
        let estimate = TodayUpNextPresentation.durationEstimate(sets: training.sets, defaultRestSeconds: rest)
        return DisclosureGroup {
            PlannedAnatomy(training: training)
                .padding(.vertical, Space.md)
        } label: {
            VStack(alignment: .leading, spacing: Space.xs) {
                Text([CountLabel.string(training.sets, "set"), estimate]
                    .compactMap(\.self).joined(separator: " · "))
                    .panelLegendType()
                    .foregroundStyle(Ink.secondary)
                Text("Planned muscles").font(.subheadline.weight(.medium))
            }
            .frame(maxWidth: .infinity, minHeight: Space.tapMin, alignment: .leading)
        }
    }

    private var exercisesSection: some View {
        VStack(alignment: .leading, spacing: Space.md) {
            exercisesHeader

            if !draft.exercises.isEmpty {
                VStack(spacing: 0) {
                    ForEach(Array(draft.exercises.enumerated()), id: \.element.id) { idx, exercise in
                        if idx > 0 {
                            seamControl(before: idx)
                        }
                        exerciseRow(exercise, at: idx)
                    }
                }
            }
        }
    }

    private var exercisesHeader: some View {
        HStack(spacing: Space.md) {
            Text("Exercises")
                .panelLegend()
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: Space.sm)
            if !draft.exercises.isEmpty {
                editToggle
            }
            Text(String(format: "%02d", draft.exercises.count))
                .panelLegendType()
                .foregroundStyle(Ink.secondary)
                .accessibilityLabel(CountLabel.string(draft.exercises.count, "exercise"))
        }
        .padding(.bottom, draft.exercises.isEmpty ? Space.md : 0)
        .overlay(alignment: .bottom) {
            Rectangle().fill(Surface.edge).frame(height: 1)
        }
    }

    private var editToggle: some View {
        Button {
            setEditing(!isEditing)
        } label: {
            Text(isEditing ? "Done" : "Edit")
                .font(Typography.sectionHeading)
                .foregroundStyle(Tint.primaryText)
                .frame(minWidth: Space.tapMin, minHeight: Space.tapMin)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("templateEditToggle")
        .accessibilityHint(isEditing ? "Returns to the exercise details" : "Shows delete buttons and drag handles for the exercises")
    }

    private func setEditing(_ on: Bool) {
        nameFieldFocused = false
        if reduceMotion {
            isEditing = on
        } else {
            withAnimation(.easeInOut(duration: 0.2)) { isEditing = on }
        }
        Haptics.selection()
    }

    // MARK: - Edit

    /// Compact list for deleting and reordering exercises. A native List
    /// is used only here: in the detailed view the seam buttons sit
    /// between rows and would compete with a drag gesture.
    private var editList: some View {
        let tags = SupersetGrouping.tags(inIDs: draft.exercises.map(\.supersetID))
        return List {
            exercisesHeader
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
                .listRowInsets(EdgeInsets(top: Space.md, leading: Space.gutter, bottom: Space.sm, trailing: Space.gutter))

            ForEach(Array(draft.exercises.enumerated()), id: \.element.id) { idx, exercise in
                editRow(exercise, tag: tags[idx])
                    .accessibilityActions { moveActions(at: idx) }
                    .listRowBackground(Color.clear)
                    .listRowSeparatorTint(Surface.edge)
                    .listRowInsets(EdgeInsets(top: 0, leading: Space.gutter, bottom: 0, trailing: Space.gutter))
            }
            .onMove { source, destination in
                guard let from = source.first else { return }
                moveExercise(from: from, to: destination, animated: false)
            }
            .onDelete(perform: removeExercises)
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .environment(\.editMode, .constant(.active))
    }

    private func editRow(_ exercise: ExerciseDraft, tag: String?) -> some View {
        HStack(spacing: Space.md) {
            Capsule(style: .continuous)
                .fill(tag == nil ? Color.clear : Tint.inProgress)
                .frame(width: 3)
                .padding(.vertical, Space.xs)
                .accessibilityHidden(true)
            if let tag {
                Text(tag)
                    .font(Typography.caption)
                    .monospacedDigit()
                    .foregroundStyle(Tint.primaryText)
                    .accessibilityLabel("Superset position \(tag)")
            }
            Text(exercise.name)
                .font(Typography.sectionHeading)
                .foregroundStyle(Ink.primary)
                .lineLimit(2)
            Spacer(minLength: 0)
        }
        .frame(minHeight: Space.tapMin)
        .padding(.vertical, Space.xs)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func moveActions(at index: Int) -> some View {
        if index > 0 {
            Button("Move up") { moveExercise(from: index, to: index - 1) }
        }
        if index < draft.exercises.count - 1 {
            Button("Move down") { moveExercise(from: index, to: index + 2) }
        }
    }

    /// `destination` is an insertion offset into the current order, as
    /// `onMove` reports it.
    private func moveExercise(from source: Int, to destination: Int, animated: Bool = true) {
        let result = SupersetGrouping.moving(
            from: source,
            to: destination,
            inIDs: draft.exercises.map(\.supersetID)
        )
        guard result.order != Array(draft.exercises.indices) else { return }
        var reordered = result.order.map { draft.exercises[$0] }
        for i in reordered.indices {
            reordered[i].supersetID = result.ids[i]
        }
        if animated, !reduceMotion {
            withAnimation(.easeInOut(duration: 0.2)) { draft.exercises = reordered }
        } else {
            draft.exercises = reordered
        }
        Haptics.selection()
    }

    // MARK: - Superset seam

    /// The tappable gap between two adjacent exercises — where the
    /// superset relationship lives. Unlinked it reads as the section
    /// divider carrying a quiet chain glyph; linked it becomes a volt
    /// bracket labelled SUPERSET. One tap links, one tap reverses.
    private func seamControl(before index: Int) -> some View {
        let seam = index - 1
        let ids = draft.exercises.map(\.supersetID)
        let linked = SupersetGrouping.isSeamLinked(at: seam, inIDs: ids)
        let letter = SupersetGrouping.groupLetter(at: seam, inIDs: ids)
        return Button {
            toggleSeam(at: seam)
        } label: {
            HStack(spacing: Space.sm) {
                seamLine(linked: linked)
                Image(systemName: "link")
                    .font(Typography.sectionHeading)
                    .foregroundStyle(linked ? Tint.primaryText : Ink.quaternary)
                if linked, let letter {
                    // The group letter makes boundaries legible: two
                    // seams reading "Superset A" are one group; "A" then
                    // "B" means two separate supersets.
                    Text("Superset \(letter)")
                        .panelLegendType()
                        .foregroundStyle(Tint.primaryText)
                }
                seamLine(linked: linked)
            }
            .frame(maxWidth: .infinity, minHeight: Space.tapMin)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(
            linked
                ? "Unlink superset \(letter ?? "") between \(draft.exercises[seam].name) and \(draft.exercises[index].name)"
                : "Link \(draft.exercises[seam].name) and \(draft.exercises[index].name) as a superset"
        )
    }

    private func seamLine(linked: Bool) -> some View {
        Rectangle()
            .fill(linked ? Tint.inProgress.opacity(0.35) : Surface.edge)
            .frame(height: 1)
            .frame(maxWidth: .infinity)
    }

    private func toggleSeam(at seam: Int) {
        let ids = draft.exercises.map(\.supersetID)
        let updated = SupersetGrouping.isSeamLinked(at: seam, inIDs: ids)
            ? SupersetGrouping.unlinkingSeam(at: seam, inIDs: ids)
            : SupersetGrouping.linkingSeam(at: seam, inIDs: ids)
        for (i, id) in updated.enumerated() {
            draft.exercises[i].supersetID = id
        }
        Haptics.soft()
    }

    private func rowPrescription(_ exercise: ExerciseDraft, history: ExerciseHistorySummary?) -> String {
        guard exercise.tracksResistance,
              let weights = exercise.resolvedLoad(history: history).weights,
              let weight = weights.first, weights.allSatisfy({ $0 == weight }),
              let load = exercise.loadMode.summaryLoadLabel(weight, unit: unit)
        else { return exercise.targetSummary }
        return "\(exercise.targetSummary) · \(load)"
    }

    private func exerciseRow(_ exercise: ExerciseDraft, at index: Int) -> some View {
        let history = sessionAnalytics?.exerciseHistorySummaries[exercise.historyKey]
        let summary = exercise.loadSummary(history: history, unit: unit)
        let tag = supersetTag(for: exercise)
        return HStack(spacing: Space.sm) {
            Button {
                nameFieldFocused = false
                if exercise.isPerSet {
                    setTarget = exercise
                } else {
                    configureTarget = .editing(exercise)
                }
            } label: {
                HStack(alignment: .firstTextBaseline, spacing: Space.md) {
                    Text(tag ?? String(format: "%02d", index + 1))
                        .font(.system(.caption, design: .monospaced, weight: .medium))
                        .foregroundStyle(Tint.primaryText)
                    VStack(alignment: .leading, spacing: Space.xs) {
                        Text(exercise.name)
                            .font(.body.weight(.semibold))
                            .foregroundStyle(Ink.studio)
                        Text(preview ? exercise.group.displayName : rowPrescription(exercise, history: history))
                            .font(.subheadline.monospacedDigit())
                            .foregroundStyle(Ink.secondary)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, minHeight: Space.rowMin, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(preview ? "\(exercise.name), \(exercise.group.displayName)" : "\(exercise.name), \(summary), \(exercise.group.displayName)")
            .accessibilityValue(tag.map { "Superset position \($0)" } ?? "")
            .accessibilityActions { moveActions(at: index) }
            .contextMenu { rowActions(exercise, at: index) }

            Menu {
                rowActions(exercise, at: index)
            } label: {
                Image(systemName: "ellipsis")
                    .foregroundStyle(Ink.secondary)
                    .frame(width: Space.tapMin, height: Space.tapMin)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Exercise \(index + 1) options")
        }
    }

    @ViewBuilder
    private func rowActions(_ exercise: ExerciseDraft, at index: Int) -> some View {
        Button("Individual sets", systemImage: "list.number") { setTarget = exercise }
        Button("Replace exercise", systemImage: "arrow.triangle.2.circlepath") {
            nameFieldFocused = false
            replacingID = exercise.id
            showPicker = true
        }
        moveActions(at: index)
        Button("Remove", systemImage: "trash", role: .destructive) { remove(exercise.id) }
    }

    private var addExerciseButton: some View {
        let primary = !draft.canSave
        return Button {
            nameFieldFocused = false
            replacingID = nil
            showPicker = true
        } label: {
            Label("Add exercise", systemImage: "plus")
                .font(Typography.sectionHeading)
                .foregroundStyle(primary ? Tint.onAccent : Ink.primary)
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(primary ? Tint.primary : Surface.cardTint, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Actions

    /// Runs once the picker has fully dismissed. Presenting the
    /// configure sheet here (rather than from the picker's onPick)
    /// guarantees the picker is gone first, avoiding the "already
    /// presenting" sheet glitch.
    private func presentConfigureForPendingPick() {
        guard let item = pendingPick else { return }
        pendingPick = nil
        _ = sessionAnalytics?.resolvedExerciseHistory(in: modelContext)
        configureTarget = .adding(item)
    }

    /// Commit a configured exercise back into the draft — replace an
    /// existing row (edit) or append a new one (add). Identity is the
    /// draft's stable UUID, preserved across the configure round-trip.
    private func applyConfigured(_ updated: ExerciseDraft) {
        var classified = updated
        if classified.classification == nil {
            switch configureTarget {
            case let .some(.adding(item)):
                classified.classification = item.classification
            case let .some(.editing(original)):
                classified.classification = original.classification
            case nil:
                break
            }
        }

        let targetID: UUID = if case .adding? = configureTarget {
            replacingID ?? classified.id
        } else {
            classified.id
        }
        if let idx = draft.exercises.firstIndex(where: { $0.id == targetID }) {
            // The superset link belongs to the row's position in the
            // list, not to the configure sheet — carry it across the
            // round-trip.
            classified.supersetID = draft.exercises[idx].supersetID
            draft.exercises[idx] = classified
        } else {
            draft.exercises.append(classified)
        }
        Haptics.soft()
    }

    private func remove(_ id: ExerciseDraft.ID) {
        if reduceMotion {
            draft.exercises.removeAll { $0.id == id }
        } else {
            withAnimation(.easeInOut(duration: 0.18)) {
                draft.exercises.removeAll { $0.id == id }
            }
        }
        normalizeSupersets()
        Haptics.soft()
    }

    /// The List animates its own row removal.
    private func removeExercises(at offsets: IndexSet) {
        draft.exercises.remove(atOffsets: offsets)
        normalizeSupersets()
        Haptics.soft()
    }

    /// A group whose member was removed may be down to one exercise —
    /// dissolve it back to straight sets.
    private func normalizeSupersets() {
        let normalized = SupersetGrouping.normalizing(draft.exercises.map(\.supersetID))
        for (i, groupID) in normalized.enumerated() {
            draft.exercises[i].supersetID = groupID
        }
    }

    /// "A1"-style tag for a draft row, derived from the current list.
    private func supersetTag(for exercise: ExerciseDraft) -> String? {
        guard let index = draft.exercises.firstIndex(where: { $0.id == exercise.id }) else {
            return nil
        }
        return SupersetGrouping.tag(at: index, inIDs: draft.exercises.map(\.supersetID))
    }
}

// MARK: - Target

/// Drives the sheet. One Identifiable wrapper means a single sheet
/// declaration can serve both create + edit entry points.
enum TemplateEditorTarget: Identifiable {
    case new(sortOrder: Int)
    case edit(WorkoutTemplate)

    var id: String {
        switch self {
        case let .new(s): "new-\(s)"
        case let .edit(t): "edit-\(t.id.uuidString)"
        }
    }
}
