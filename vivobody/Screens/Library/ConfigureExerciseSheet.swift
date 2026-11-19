//
//  ConfigureExerciseSheet.swift
//  vivobody
//
//  Bottom sheet that configures one exercise's plan — Sets, Target
//  reps, and Weight — before it lands in a template. Presented from
//  the template builder: either after picking a new exercise from
//  the catalog (.adding) or by tapping an already-configured row to
//  revise it (.editing).
//
//  Same instrument language as the rest of the app: huge monospaced
//  numerals you scrub with a vertical drag (BareScrubber), a quiet
//  kicker header, starting-load controls, a target preview, and a single lime
//  CTA. Nothing is persisted here — the sheet hands a value-type
//  ExerciseDraft back to the builder via `onCommit`, and the builder
//  decides when (and whether) to write it through to SwiftData.
//

import SwiftUI
import VivoKit

/// The scrubbed plan fields, compared against their opening values to
/// tell whether Cancel would discard anything.
private struct ConfigureValues: Equatable {
    var sets: Int
    var reps: Int
    var weight: Double
    var loadPolicy: TemplateLoadPolicy
    var hasStartingLoad: Bool
    var duration: Double
}

/// What the configure sheet is operating on. Driven as an
/// Identifiable so the builder can present it via `.sheet(item:)`.
enum ConfigureExerciseTarget: Identifiable {
    /// A fresh catalog pick — targets from the catalog, load from history or the catalog default.
    case adding(ExerciseCatalogItem)
    /// An existing draft row being revised — fields prefilled.
    case editing(ExerciseDraft)

    var id: String {
        switch self {
        case let .adding(item): "add-\(item.id.uuidString)"
        case let .editing(draft): "edit-\(draft.id.uuidString)"
        }
    }
}

struct ConfigureExerciseSheet: View {
    let target: ConfigureExerciseTarget
    let onCommit: (ExerciseDraft) -> Void

    @Environment(\.dismiss) private var dismiss

    @AppStorage(SettingsKey.weightUnit)
    private var unitRaw: String = SettingsDefaults.weightUnit

    private var unit: WeightUnit {
        WeightUnit(rawValue: unitRaw) ?? .lb
    }

    @State private var sets: Int
    @State private var reps: Int
    /// Canonical lb — scrubbed in display units, stored as lb.
    @State private var weight: Double
    @State private var loadPolicy: TemplateLoadPolicy
    @State private var hasStartingLoad: Bool
    private let lastWeights: [Double]
    private let lastDate: Date?
    /// Hold length (seconds) — used only in `.duration` mode.
    @State private var duration: Double
    @State private var initialValues: ConfigureValues

    private let name: String
    private let catalogItemID: UUID?
    private let catalogID: String?
    private let familyID: String?
    private let group: MuscleGroup
    private let muscleInvolvement: Muscle.Involvement
    private let classification: ExerciseClassification?
    private let mode: TrackingMode
    private let modality: ExerciseModality
    private let loadMode: ExerciseLoadMode
    private let bodyweightFraction: Double
    private let isEditing: Bool
    private let draftID: UUID
    private let originalDraft: ExerciseDraft?

    private var tracksResistance: Bool {
        ExerciseResistanceCapability.tracksResistance(
            loadMode: loadMode,
            equipment: classification?.equipment
        )
    }

    init(target: ConfigureExerciseTarget, history: ExerciseHistorySummary? = nil, onCommit: @escaping (ExerciseDraft) -> Void) {
        self.target = target
        self.onCommit = onCommit
        let signature: ExercisePerformanceSignature = switch target {
        case let .adding(item): item.performanceSignature
        case let .editing(draft):
            ExercisePerformanceSignature(modality: draft.modality, trackingMode: draft.trackingMode,
                                         loadMode: draft.loadMode, bodyweightFraction: draft.bodyweightFraction, tracksResistance: draft.tracksResistance)
        }
        let last = history?.mostRecentInstance(matching: signature)
        lastWeights = last?.completedSetPrescription.map(\.weight) ?? []
        lastDate = last?.date
        let initial: ConfigureValues
        switch target {
        case let .adding(item):
            name = item.name
            catalogItemID = item.id
            catalogID = item.catalogID
            familyID = item.familyID
            group = item.group
            muscleInvolvement = item.muscleInvolvement
            classification = item.classification
            mode = item.trackingMode
            modality = item.modality
            loadMode = item.loadMode
            bodyweightFraction = item.bodyweightFraction
            // The catalog default counts as the starting load, matching how a
            // mid-workout add seeds the same exercise.
            initial = ConfigureValues(
                sets: 3,
                reps: item.defaultReps,
                weight: lastWeights.first ?? item.defaultWeightSeed,
                loadPolicy: .lastWorkout,
                hasStartingLoad: true,
                duration: item.defaultDuration > 0 ? item.defaultDuration : 45
            )
            isEditing = false
            draftID = UUID()
            originalDraft = nil
        case let .editing(draft):
            name = draft.name
            catalogItemID = draft.catalogItemID
            catalogID = draft.catalogID
            familyID = draft.familyID
            group = draft.group
            muscleInvolvement = Muscle.Involvement(snapshot: draft.muscleInvolvementSnapshot)
            classification = draft.classification
            mode = draft.trackingMode
            modality = draft.modality
            loadMode = draft.loadMode
            bodyweightFraction = draft.bodyweightFraction
            initial = ConfigureValues(
                sets: draft.plannedSets,
                reps: draft.plannedReps,
                weight: draft.plannedWeight,
                loadPolicy: draft.loadPolicy,
                hasStartingLoad: draft.hasStartingLoad,
                duration: draft.plannedDuration > 0 ? draft.plannedDuration : 45
            )
            isEditing = true
            draftID = draft.id
            originalDraft = draft
        }
        _sets = State(initialValue: initial.sets)
        _reps = State(initialValue: initial.reps)
        _weight = State(initialValue: initial.weight)
        _loadPolicy = State(initialValue: initial.loadPolicy)
        _hasStartingLoad = State(initialValue: initial.hasStartingLoad)
        _duration = State(initialValue: initial.duration)
        _initialValues = State(initialValue: initial)
    }

    private var currentValues: ConfigureValues {
        ConfigureValues(
            sets: sets,
            reps: reps,
            weight: weight,
            loadPolicy: loadPolicy,
            hasStartingLoad: hasStartingLoad,
            duration: duration
        )
    }

    private var hasChanges: Bool {
        currentValues != initialValues
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.section) {
                    header

                    valueRow(label: "Sets") {
                        BareScrubber(
                            value: setsBinding,
                            range: 1 ... 12,
                            step: 1,
                            pointsPerStep: 18,
                            fontSize: 56,
                            numberColor: Ink.primary,
                            accessibilityLabel: "Sets",
                            showsScrubHint: true
                        )
                    }

                    SectionDivider()

                    switch mode {
                    case .reps:
                        valueRow(label: "Target reps") {
                            BareScrubber(
                                value: repsBinding,
                                range: RepCount.range,
                                step: 1,
                                pointsPerStep: 16,
                                fontSize: 56,
                                numberColor: Ink.primary,
                                accessibilityLabel: "Target reps",
                                showsScrubHint: true
                            )
                        }
                    case .duration:
                        valueRow(label: modality.durationLabel) {
                            BareScrubber(
                                value: durationBinding,
                                range: DurationFormatter.scrubRange,
                                step: DurationFormatter.scrubStep,
                                pointsPerStep: 10,
                                fontSize: 56,
                                numberColor: Ink.primary,
                                formatter: { DurationFormatter.string($0) },
                                accessibilityLabel: modality.durationLabel,
                                showsScrubHint: true
                            )
                        }
                    }

                    if tracksResistance {
                        SectionDivider()
                        TemplateLoadControls(policy: $loadPolicy, weight: $weight, hasStartingLoad: $hasStartingLoad,
                                             loadMode: loadMode, unit: unit, lastWeights: lastWeights, lastDate: lastDate,
                                             showsScrubHint: true, showsMissingLoadNote: false)
                    }
                }
                .padding(.top, Space.lg)
                .padding(.bottom, Space.xxl)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .contentMargins(.horizontal, Space.gutter, for: .scrollContent)
            .scrollBounceBehavior(.basedOnSize, axes: .vertical)
            .screenBackground()
            .safeAreaBar(edge: .bottom) { commitBar }
            .navigationTitle(isEditing ? "Edit Exercise" : "Configure")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    EditorCancelButton(hasChanges: hasChanges) { dismiss() }
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(hasChanges ? .hidden : .visible)
        .interactiveDismissDisabled(hasChanges)
    }

    // MARK: - Header

    private var header: some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            Text(group.displayName)
                .sectionLabelStyle(Opacity.soft)
            Text(name)
                .font(Typography.title)
                .foregroundStyle(Ink.primary)
                .lineLimit(2)
                .minimumScaleFactor(0.7)
        }
    }

    // MARK: - Value row

    private func valueRow(
        label: String,
        @ViewBuilder scrubber: () -> some View
    ) -> some View {
        VStack(alignment: .leading, spacing: Space.sm) {
            Text(label)
                .sectionLabelStyle(Opacity.medium)
            scrubber()
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: - Commit bar

    private var commitBar: some View {
        VStack(spacing: Space.sm) {
            commitButton
            if !canCommit {
                Text(commitRequirement)
                    .font(Typography.caption)
                    .foregroundStyle(Ink.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
            }
        }
        .padding(.horizontal, Space.gutter)
        .padding(.top, Space.md)
        .padding(.bottom, Space.sm)
    }

    private var commitButton: some View {
        PrimaryActionButton(
            title: isEditing ? "Save changes" : "Add to template",
            subtitle: Text(previewLine),
            inputLabels: isEditing
                ? ["Save changes", "Save", "Done"]
                : ["Add to template", "Add", "Save"]
        ) {
            onCommit(buildDraft())
            dismiss()
        }
        .disabled(!canCommit)
        .opacity(canCommit ? 1 : Opacity.soft)
        .accessibilityHint(canCommit ? "" : commitRequirement)
    }

    private var commitRequirement: String {
        loadPolicy == .fixed
            ? "Set the \(loadMode.inputLabel.lowercased()) to continue"
            : "Set the first workout \(loadMode.inputLabel.lowercased()) to continue"
    }

    private var canCommit: Bool {
        !tracksResistance || hasStartingLoad || (loadPolicy == .lastWorkout && !lastWeights.isEmpty)
    }

    private var previewLine: String {
        mode == .reps ? "\(CountLabel.string(sets, "set")) · \(CountLabel.string(reps, "rep"))"
            : "\(CountLabel.string(sets, "set")) · \(DurationFormatter.string(duration)) \(modality.durationLabelLowercased)"
    }

    // MARK: - Bindings

    private var setsBinding: Binding<Double> {
        Binding(
            get: { Double(sets) },
            set: { sets = Int($0) }
        )
    }

    private var repsBinding: Binding<Double> {
        Binding(
            get: { Double(reps) },
            set: { reps = Int($0) }
        )
    }

    private var durationBinding: Binding<Double> {
        Binding(
            get: { duration },
            set: { duration = $0 }
        )
    }

    // MARK: - Draft

    private func buildDraft() -> ExerciseDraft {
        if let originalDraft, originalDraft.isPerSet {
            return ExerciseDraft(
                id: draftID,
                name: name,
                catalogItemID: originalDraft.catalogItemID,
                catalogID: originalDraft.catalogID,
                familyID: originalDraft.familyID,
                group: group,
                plannedSets: originalDraft.plannedSets,
                plannedReps: originalDraft.plannedReps,
                plannedWeight: originalDraft.plannedWeight,
                loadPolicy: .fixed,
                hasStartingLoad: originalDraft.hasStartingLoad,
                muscleInvolvement: Muscle.Involvement(snapshot: originalDraft.muscleInvolvementSnapshot),
                classification: originalDraft.classification,
                trackingMode: mode,
                modality: originalDraft.modality,
                loadMode: originalDraft.loadMode,
                bodyweightFraction: originalDraft.bodyweightFraction,
                plannedDuration: originalDraft.plannedDuration,
                isPerSet: true,
                sets: originalDraft.sets
            )
        }

        return ExerciseDraft(
            id: draftID,
            name: name,
            catalogItemID: catalogItemID,
            catalogID: catalogID,
            familyID: familyID,
            group: group,
            plannedSets: sets,
            plannedReps: reps,
            plannedWeight: tracksResistance ? weight : 0,
            loadPolicy: loadPolicy,
            hasStartingLoad: hasStartingLoad,
            muscleInvolvement: muscleInvolvement,
            classification: classification,
            trackingMode: mode,
            modality: modality,
            loadMode: loadMode,
            bodyweightFraction: bodyweightFraction,
            plannedDuration: duration,
            isPerSet: false,
            sets: []
        )
    }
}
