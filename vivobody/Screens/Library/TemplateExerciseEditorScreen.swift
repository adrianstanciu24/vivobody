//
//  TemplateExerciseEditorScreen.swift
//  vivobody
//
//  Individual targets stay local until the complete set list is confirmed.
//

import SwiftUI
import VivoKit

struct TemplateExerciseEditorScreen: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage(SettingsKey.weightUnit) private var unitRaw = SettingsDefaults.weightUnit
    let original: ExerciseDraft
    let onCommit: (ExerciseDraft) -> Void
    @State private var initialSets: [SetDraft]
    @State private var sets: [SetDraft]

    init(exercise: ExerciseDraft, history: ExerciseHistorySummary?, onCommit: @escaping (ExerciseDraft) -> Void) {
        original = exercise
        self.onCommit = onCommit
        let weights = exercise.resolvedLoad(history: history).weights ?? []
        let initial = exercise.isPerSet ? exercise.sets : (0 ..< exercise.plannedSets).map { index in
            SetDraft(weight: weights.indices.contains(index) ? weights[index] : exercise.plannedWeight,
                     reps: exercise.plannedReps, duration: exercise.plannedDuration)
        }
        _initialSets = State(initialValue: initial)
        _sets = State(initialValue: initial)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.lg) {
                    Text(original.name).font(Typography.title)
                    Text(original.tracksResistance ? "Each set keeps its own targets and fixed weight." : "Each set keeps its own target.")
                        .font(.subheadline).foregroundStyle(Ink.secondary)
                    ForEach(Array(sets.enumerated()), id: \.element.id) { index, set in
                        setRow(index, id: set.id)
                    }
                    Button("Add set", systemImage: "plus") {
                        guard let last = sets.last else { return }
                        sets.append(SetDraft(weight: last.weight, reps: last.reps, duration: last.duration))
                    }
                    .frame(minHeight: Space.tapMin)
                }
                .padding(Space.gutter)
            }
            .screenBackground()
            .navigationTitle("Individual sets")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    EditorCancelButton(hasChanges: sets != initialSets) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save changes") {
                        var updated = original
                        updated.sets = sets
                        updated.isPerSet = true
                        updated.loadPolicy = .fixed
                        updated.hasStartingLoad = true
                        onCommit(updated)
                        dismiss()
                    }
                    .disabled(sets.isEmpty)
                }
            }
        }
        .interactiveDismissDisabled(sets != initialSets)
    }

    private func setRow(_ index: Int, id: UUID) -> some View {
        let unit = WeightUnit(rawValue: unitRaw) ?? .lb
        return VStack(alignment: .leading, spacing: Space.sm) {
            Divider()
            HStack {
                Text("Set \(index + 1)").font(.headline)
                Spacer()
                Button("Remove set", systemImage: "minus.circle", role: .destructive) {
                    sets.removeAll { $0.id == id }
                }
                .labelStyle(.iconOnly)
                .frame(minWidth: Space.tapMin, minHeight: Space.tapMin)
                .disabled(sets.count <= 1)
            }
            if original.trackingMode == .duration {
                EditorValueRow(label: original.modality.durationLabel) {
                    BareScrubber(value: value(id, get: { $0.duration }, set: { $0.duration = $1 }),
                                 range: DurationFormatter.scrubRange, step: DurationFormatter.scrubStep,
                                 pointsPerStep: 10, fontSize: 36, numberColor: Ink.primary,
                                 formatter: { DurationFormatter.string($0) }, accessibilityLabel: "Set \(index + 1) duration")
                }
            } else {
                EditorValueRow(label: "Reps") {
                    BareScrubber(value: value(id, get: { Double($0.reps) }, set: { $0.reps = Int($1) }),
                                 range: RepCount.range, step: 1, pointsPerStep: 16, fontSize: 36,
                                 numberColor: Ink.primary, accessibilityLabel: "Set \(index + 1) reps")
                }
            }
            if original.tracksResistance {
                EditorValueRow(label: original.loadMode.inputLabel) {
                    BareScrubber(value: value(id, get: { WeightFormatter.toDisplay($0.weight, unit: unit) },
                                              set: { $0.weight = WeightFormatter.toCanonical($1, unit: unit) }),
                                 range: unit.strengthRange, step: unit.strengthStep, pointsPerStep: 8, fontSize: 36,
                                 unit: unit.symbol, numberColor: Ink.primary,
                                 accessibilityLabel: "Set \(index + 1) \(original.loadMode.inputLabel)")
                }
            }
        }
    }

    private func value(_ id: UUID, get: @escaping (SetDraft) -> Double,
                       set: @escaping (inout SetDraft, Double) -> Void) -> Binding<Double>
    {
        Binding(get: { sets.first { $0.id == id }.map(get) ?? 0 }, set: { newValue in
            guard let index = sets.firstIndex(where: { $0.id == id }) else { return }
            set(&sets[index], newValue)
        })
    }
}
