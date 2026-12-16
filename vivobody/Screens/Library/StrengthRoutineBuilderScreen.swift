//
//  StrengthRoutineBuilderScreen.swift
//  vivobody
//
//  Compact planning and one-day-at-a-time review for a generated strength
//  routine. The screen's one decision is: choose a workable starting week,
//  inspect each day, then save every day together as editable templates.
//

import SwiftData
import SwiftUI
import VivoKit

struct StrengthRoutineBuilderScreen: View {
    @Environment(\.dismiss) var dismiss
    @Environment(\.modelContext) var modelContext
    @Environment(\.sessionAnalytics) var sessionAnalytics

    var onSaved: ((WorkoutTemplate) -> Void)? = nil
    @Query var existing: [WorkoutTemplate]
    @AppStorage(SettingsKey.weightUnit) var unitRaw = SettingsDefaults.weightUnit
    @State var drafts: [StrengthRoutineSlotID: ExerciseDraft] = [:]
    @State var editing: RoutineEdit?
    @State var choosingSchedule = false
    @State var confirmingReset = false
    @State var editedDraft = false
    @Query var catalogItems: [ExerciseCatalogItem]

    @State var weekdays: Set<StrengthRoutineWeekday> = [.monday, .wednesday, .friday]
    @State var sessionDuration: StrengthRoutineSessionDuration = .minutes30
    @State var goal: StrengthRoutineGoal = .balanced
    @State var availableEquipment: Set<Equipment> = []
    @State var emphasis: MuscleGroup?
    @State var includedCatalogIDs: Set<String> = []
    @State var excludedCatalogIDs: Set<String> = []
    @State var preferFamiliar = true
    @State var lockedSelections: [StrengthRoutineSlotID: String] = [:]
    @State var familiarityByCatalogID: [String: StrengthRoutineFamiliarity] = [:]

    @State var plan: StrengthRoutinePlan?
    @State var selectedDayValue = StrengthRoutineWeekday.monday.rawValue
    @State var showsPreferences = false
    @State var showsGapDetails = false
    @State var pickerTarget: StrengthRoutinePickerTarget?
    @State var saveError: SaveErrorBox?

    var body: some View {
        NavigationStack {
            Group {
                if plan == nil {
                    planningContent
                } else {
                    reviewContent
                }
            }
            .screenBackground()
            .navigationTitle(plan == nil ? "Build my week" : "Review your week")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbarContent }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                bottomAction
            }
            .sheet(item: $pickerTarget) { target in
                ExercisePickerSheet(purpose: pickerPurpose(for: target)) { item in
                    applyPickedExercise(item, to: target)
                }
            }
            .sheet(item: $editing) { edit in
                ConfigureExerciseSheet(target: .editing(edit.draft),
                                       history: sessionAnalytics?.exerciseHistorySummaries[edit.draft.historyKey])
                { updated in
                    drafts[edit.id] = updated
                    editedDraft = true
                    lockedSelections[edit.id] = updated.catalogID
                }
            }
            .confirmationDialog("Save your week", isPresented: $choosingSchedule, titleVisibility: .visible) {
                Button("Add to schedule") { savePlan(.add) }
                if existing.contains(where: \.isScheduled) {
                    Button("Replace schedule", role: .destructive) { savePlan(.replace) }
                }
                Button("Save unscheduled") { savePlan(.unscheduled) }
                Button("Cancel", role: .cancel) {}
            } message: { Text(scheduleMessage) }
            .confirmationDialog("Return to planning?", isPresented: $confirmingReset, titleVisibility: .visible) {
                Button("Discard draft", role: .destructive) { resetDraft() }
                Button("Keep editing", role: .cancel) {}
            } message: { Text("Your settings will stay, but exercise edits and locks will be lost.") }
            .interactiveDismissDisabled(plan != nil)
            .saveErrorAlert($saveError)
            .task { loadFamiliarity() }
        }
    }

    // MARK: - Planning

    private var planningContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.xl) {
                trainingDaysSection
                goalSection
                durationSection
                equipmentSection
                preferencesSection
            }
            .padding(.top, Space.md)
            .padding(.bottom, Space.xxl)
        }
        .contentMargins(.horizontal, Space.gutter, for: .scrollContent)
        .scrollBounceBehavior(.basedOnSize, axes: .vertical)
        .scrollEdgeEffectStyle(.soft, for: .bottom)
    }

    private var trainingDaysSection: some View {
        VStack(alignment: .leading, spacing: Space.md) {
            Text("How often do you train?")
                .font(.system(.title, design: .rounded, weight: .semibold))
                .foregroundStyle(Ink.studio)
                .accessibilityIdentifier("strengthRoutineBuilder")
            WeekdayStrip { value in
                if let weekday = StrengthRoutineWeekday(rawValue: value) {
                    let selected = weekdays.contains(weekday)
                    Button {
                        toggleWeekday(weekday)
                        Haptics.selection()
                    } label: {
                        Text(WeekdayLabels.short(value))
                            .font(.system(.caption, design: .monospaced, weight: .semibold))
                            .foregroundStyle(selected ? Tint.onAccent : Ink.primary)
                            .frame(minWidth: Space.tapMin, maxWidth: .infinity, minHeight: Space.tapMin)
                            .background(selected ? Tint.primary : Surface.cardTint, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(weekday.fullName)
                    .accessibilityValue(selected ? "Selected" : "Not selected")
                    .accessibilityAddTraits(selected ? .isSelected : [])
                    .accessibilityIdentifier("strengthRoutineWeekday\(weekday.fullName)")
                }
            }
            Text(canBuild ? "\(weekdays.count) days per week · \(weekdays.count == 4 ? "Upper / lower" : "Full body")"
                : "Choose 2 to 4 training days.")
                .font(.subheadline)
                .foregroundStyle(canBuild ? Ink.secondary : Tint.primaryText)
        }
    }

    private var goalSection: some View {
        VStack(alignment: .leading, spacing: Space.sm) {
            JournalHeading(title: "Goal", trailing: nil)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Space.sm) { goalChoices }
                VStack(alignment: .leading, spacing: Space.sm) { goalChoices }
            }
        }
    }

    private var goalChoices: some View {
        ForEach(StrengthRoutineGoal.allCases, id: \.self) { choice in
            StrengthRoutineChoiceChip(
                label: choice.title,
                isSelected: goal == choice,
                action: { goal = choice },
                accessibilityIdentifier: "strengthRoutineGoal\(choice.rawValue.capitalized)"
            )
        }
    }

    private var durationSection: some View {
        VStack(alignment: .leading, spacing: Space.sm) {
            JournalHeading(title: "Workout length", trailing: "Approximate")
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Space.sm) { durationChoices }
                VStack(alignment: .leading, spacing: Space.sm) { durationChoices }
            }
        }
    }

    private var durationChoices: some View {
        ForEach(StrengthRoutineSessionDuration.allCases, id: \.self) { duration in
            StrengthRoutineChoiceChip(
                label: "\(duration.minutes) min",
                isSelected: sessionDuration == duration,
                action: { sessionDuration = duration },
                accessibilityIdentifier: "strengthRoutineDuration\(duration.minutes)"
            )
        }
    }

    private var equipmentSection: some View {
        VStack(alignment: .leading, spacing: Space.sm) {
            JournalHeading(
                title: "Equipment",
                trailing: "Bodyweight included"
            )
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 145), spacing: Space.sm, alignment: .leading)], alignment: .leading, spacing: Space.sm) {
                ForEach(availableEquipmentChoices, id: \.self) { equipment in
                    StrengthRoutineChoiceChip(
                        label: equipment.displayName,
                        isSelected: availableEquipment.contains(equipment),
                        action: { toggleEquipment(equipment) },
                        accessibilityIdentifier: equipmentIdentifier(equipment)
                    )
                }
            }
        }
    }

    private var preferencesSection: some View {
        DisclosureGroup(isExpanded: $showsPreferences) {
            StrengthRoutineBuilderPreferences(
                emphasis: $emphasis,
                preferFamiliar: $preferFamiliar,
                includedItems: preferredItems,
                excludedItems: avoidedItems,
                onAddIncluded: { pickerTarget = .include },
                onRemoveIncluded: { includedCatalogIDs.remove($0) },
                onAddExcluded: { pickerTarget = .avoid },
                onRemoveExcluded: { excludedCatalogIDs.remove($0) }
            )
            .padding(.top, Space.md)
            .padding(.bottom, Space.md)
        } label: {
            Text("Preferences")
                .font(Typography.title)
                .foregroundStyle(Ink.primary)
                .frame(maxWidth: .infinity, minHeight: Space.tapMin, alignment: .leading)
        }
        .tint(Ink.tertiary)
    }

    // MARK: - Review

    private var reviewContent: some View {
        ScrollView {
            if let plan {
                VStack(alignment: .leading, spacing: Space.lg) {
                    StrengthRoutineSummaryCard(days: plan.days.count, exercises: plan.exercises.count,
                                               minutes: sessionDuration.minutes, status: plan.gaps.isEmpty ? "Ready" : "Review gaps")
                        .accessibilityIdentifier("strengthRoutineReview")
                    if !plan.gaps.isEmpty {
                        StrengthRoutineGapStatus(messages: displayedGapMessages(in: plan), isExpanded: $showsGapDetails)
                    }
                    if plan.hasBlockingGaps {
                        recovery
                    }
                    DisclosureGroup("Planned muscles for the week") {
                        PlannedAnatomy(training: PlannedTraining(exercises: Array(drafts.values)))
                    }
                    .frame(minHeight: Space.tapMin)
                    StrengthRoutineDaySelector(days: dayChoices(for: plan), selection: $selectedDayValue)
                    selectedDaySection(in: plan)
                    Button(action: regenerateUnlocked) {
                        Label("Regenerate unlocked", systemImage: "arrow.clockwise")
                            .font(.headline)
                            .frame(maxWidth: .infinity, minHeight: Space.rowMin)
                    }
                    .accessibilityIdentifier("strengthRoutineRegenerate")
                }
                .padding(.top, Space.sm)
                .padding(.bottom, Space.xxl)
            }
        }
        .contentMargins(.horizontal, Space.gutter, for: .scrollContent)
        .scrollBounceBehavior(.basedOnSize, axes: .vertical)
    }

    private var recovery: some View {
        VStack(alignment: .leading, spacing: Space.sm) {
            Text("These choices leave gaps. Try a shorter workout, add equipment or change your preferences.")
                .font(.subheadline).foregroundStyle(Ink.secondary)
            Button("Adjust choices", action: returnToPlanning)
                .frame(minHeight: Space.tapMin)
        }
    }

    @ViewBuilder
    private func selectedDaySection(in plan: StrengthRoutinePlan) -> some View {
        if let day = selectedDay(in: plan) {
            let slots = day.slots.filter { $0.exercise != nil }
            let exercises = slots.compactMap { drafts[$0.id] }
            VStack(alignment: .leading, spacing: Space.sm) {
                JournalHeading(title: day.title, trailing: CountLabel.string(exercises.count, "exercise"))
                ForEach(Array(slots.enumerated()), id: \.element.id) { index, slot in
                    if let exercise = slot.exercise, let draft = drafts[slot.id] {
                        StrengthRoutineExerciseRow(
                            exercise: exerciseDisplay(exercise, in: slot, day: day, position: index + 1, count: slots.count),
                            onToggleLock: { toggleLock(slot) },
                            onSwap: { pickerTarget = .swap(slot.id) },
                            onEdit: { editing = RoutineEdit(id: slot.id, draft: draft) }
                        )
                        Divider()
                    }
                }
                DisclosureGroup("Planned muscles for \(day.weekday.fullName)") {
                    PlannedAnatomy(training: PlannedTraining(exercises: exercises))
                }
                .frame(minHeight: Space.tapMin)
            }
        }
    }

    private func returnToPlanning() {
        if !editedDraft, lockedSelections.isEmpty {
            resetDraft()
        } else {
            confirmingReset = true
        }
    }

    private func resetDraft() {
        plan = nil
        drafts.removeAll()
        editedDraft = false
        lockedSelections.removeAll()
    }

    // MARK: - Chrome

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            if plan == nil {
                Button("Cancel") { dismiss() }
            } else {
                Button("Plan", action: returnToPlanning)
            }
        }
    }

    private var bottomAction: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(Surface.edge)
                .frame(height: 0.5)
                .accessibilityHidden(true)

            if plan == nil {
                bottomButton(
                    title: "Review my week",
                    enabled: canBuild,
                    identifier: "strengthRoutineBuild",
                    action: buildRoutine
                )
            } else {
                if drafts.values.contains(where: \.tracksResistance) {
                    Text("Tap an exercise to edit. Weights use your last workout or editable catalog defaults.")
                        .font(.footnote).foregroundStyle(Ink.secondary).padding(.horizontal, Space.gutter).padding(.top, Space.sm)
                }
                bottomButton(
                    title: "Save routine",
                    enabled: canSavePlan,
                    identifier: "strengthRoutineSave",
                    action: { choosingSchedule = true }
                )
            }
        }
        .background(Surface.background)
    }

    private func bottomButton(
        title: String,
        enabled: Bool,
        identifier: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(title)
                .frame(maxWidth: .infinity)
        }
        .primaryButtonStyle()
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.45)
        .accessibilityIdentifier(identifier)
        .padding(.horizontal, Space.gutter)
        .padding(.vertical, Space.md)
    }

    // MARK: - State adapters

    var builderInput: StrengthRoutineBuilderInput {
        StrengthRoutineBuilderInput(
            weekdays: weekdayChoices.filter(weekdays.contains),
            sessionDuration: sessionDuration,
            goal: goal,
            availableEquipment: availableEquipment,
            emphasis: emphasis,
            includedCatalogIDs: includedCatalogIDs,
            excludedCatalogIDs: excludedCatalogIDs,
            preferFamiliar: preferFamiliar,
            lockedSelections: lockedSelections
        )
    }

    var candidates: [StrengthRoutineCandidate] {
        catalogItems.compactMap { item in
            guard
                let catalogID = item.catalogID,
                item.modality.supportsHardSetAnalytics,
                let record = CatalogData.record(forCatalogID: catalogID)
            else { return nil }
            return StrengthRoutineCandidate(
                record: record,
                isFavorite: item.isFavorite,
                familiarity: familiarityByCatalogID[catalogID] ?? .none
            )
        }
    }

    private var canBuild: Bool {
        (2 ... 4).contains(weekdays.count)
    }

    private var canSavePlan: Bool {
        guard let plan else { return false }
        return !plan.days.isEmpty && !plan.hasBlockingGaps && drafts.count == plan.exercises.count
    }

    private var availableEquipmentChoices: [Equipment] {
        let authored = Set(catalogItems.filter { item in
            item.catalogID != nil && item.modality.supportsHardSetAnalytics
        }.map(\.equipment))
        return Equipment.allCases.filter {
            $0 != .bodyweight && authored.contains($0)
        }
    }

    var weekdayChoices: [StrengthRoutineWeekday] {
        WeekdayLabels.ordered().compactMap(StrengthRoutineWeekday.init(rawValue:))
    }

    private var preferredItems: [ExerciseCatalogItem] {
        preferenceItems(matching: includedCatalogIDs)
    }

    private var avoidedItems: [ExerciseCatalogItem] {
        preferenceItems(matching: excludedCatalogIDs)
    }
}

enum StrengthRoutinePickerTarget: Identifiable {
    case include
    case avoid
    case swap(StrengthRoutineSlotID)

    var id: String {
        switch self {
        case .include: "include"
        case .avoid: "avoid"
        case let .swap(slotID):
            "swap-\(slotID.weekday.rawValue)-\(slotID.kind.title)-\(slotID.occurrence)"
        }
    }
}

struct RoutineEdit: Identifiable {
    let id: StrengthRoutineSlotID
    let draft: ExerciseDraft
}
