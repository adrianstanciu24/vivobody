//
//  EditSetSheet.swift
//  vivobody
//
//  Small modal for correcting a previously-completed set when the
//  user mis-logged its weight or reps. Changes apply immediately to
//  the in-memory WorkoutSet. Persistence happens once when the scrub
//  settles, or when the scene deactivates or sheet dismisses. RIR remains
//  an immediate semantic save. Cancel restores the values from when the
//  sheet opened; while they differ, swipe-to-dismiss is disabled so the
//  user chooses Done or Cancel explicitly.
//
//  Visually it speaks the active card's instrument language: bare
//  scrubbable numerals (no chip, no card chrome) with silkscreen
//  legends, laid out like a smaller echo of the hero — weight over
//  "× reps", or duration over its load line. The sheet sits on an
//  elevated surface (bright card tint over black) so it reads as a
//  layer ABOVE the panel, never as more of the same black.
//

import SwiftData
import SwiftUI
import VivoKit

struct EditSetSheet: View {
    @Bindable var set: WorkoutSet
    var onImmediateUpdate: (() -> Void)? = nil
    var onScrubEnded: (() -> Void)? = nil
    /// Deletes the set through the presenter's existing delete path and
    /// closes the sheet. Without it the sheet offers no delete.
    var onDelete: (() -> Void)? = nil

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @State private var saveError: SaveErrorBox? = nil
    @State private var hasPendingChanges: Bool = false
    @State private var original: EditableValues? = nil
    @State private var isConfirmingDelete: Bool = false
    @State private var isDeleting: Bool = false

    @AppStorage(SettingsKey.weightUnit)
    private var unitRaw: String = SettingsDefaults.weightUnit

    /// Every field the sheet can write, captured on open so Cancel can
    /// put the set back exactly as it was.
    private struct EditableValues: Equatable {
        var weight: Double
        var reps: Int
        var duration: TimeInterval
        var repsInReserve: Int
        var rirLogged: Bool

        init(_ set: WorkoutSet) {
            weight = set.weight
            reps = set.reps
            duration = set.duration
            repsInReserve = set.repsInReserve
            rirLogged = set.rirLogged
        }

        func apply(to set: WorkoutSet) {
            set.weight = weight
            set.reps = reps
            set.duration = duration
            set.repsInReserve = repsInReserve
            set.rirLogged = rirLogged
        }
    }

    private var hasChanges: Bool {
        guard let original else { return false }
        return EditableValues(set) != original
    }

    /// Measured height of the instrument cluster. The sheet hugs its
    /// content instead of claiming the medium detent — mode, load
    /// legends, and Dynamic Type all change the cluster's height, so
    /// it is read from layout rather than hardcoded.
    @State private var contentHeight: CGFloat = 400

    /// The inline navigation bar sits above the measured content and
    /// must be added back into the detent height.
    private static let navigationBarAllowance: CGFloat = 56

    /// The set's tracking mode comes from its owning exercise —
    /// decides whether we edit reps or a timed effort.
    private var mode: TrackingMode {
        self.set.exercise?.trackingMode ?? .reps
    }

    private var modality: ExerciseModality {
        self.set.exercise?.modality ?? .dynamicStrength
    }

    private var loadMode: ExerciseLoadMode {
        self.set.exercise?.loadMode ?? .external
    }

    private var tracksResistance: Bool {
        self.set.exercise?.tracksResistance ?? true
    }

    /// Shares the per-exercise step chosen on the active card.
    private var durationStep: Double {
        guard let exercise = set.exercise, let itemID = exercise.catalogItemID else {
            return DurationFormatter.scrubStep
        }
        return DurationFormatter.resolvedStep(
            preferred: ExerciseScrubStepStore.load(
                catalogID: exercise.catalogID,
                catalogItemID: itemID
            ).duration
        )
    }

    /// 1-based position of this set inside its exercise — the sheet
    /// names what it's editing ("Set 2 of 3") so a pip tap never
    /// opens onto an anonymous number.
    private var setOrdinal: Int? {
        guard let exercise = set.exercise else { return nil }
        return exercise.orderedSets.firstIndex(where: { $0.id == set.id }).map { $0 + 1 }
    }

    private var setCount: Int {
        self.set.exercise?.orderedSets.count ?? 0
    }

    /// BareScrubber operates on Double; reps live as Int in the
    /// model. Round on every set so the model stays integer-clean.
    private var repsBinding: Binding<Double> {
        Binding(
            get: { Double(set.reps) },
            set: {
                set.reps = Int($0.rounded())
                hasPendingChanges = true
            }
        )
    }

    private var weightBinding: Binding<Double> {
        Binding(
            get: { set.weight },
            set: {
                set.weight = $0
                hasPendingChanges = true
            }
        )
    }

    private var durationBinding: Binding<Double> {
        Binding(
            get: { set.duration },
            set: {
                set.duration = $0
                hasPendingChanges = true
            }
        )
    }

    /// Writing RIR here marks it explicitly logged, so effort stats
    /// can tell a real reading apart from the default-2 placeholder.
    private var rirBinding: Binding<Int?> {
        Binding(
            get: { set.rirLogged ? set.repsInReserve : nil },
            set: {
                guard let rir = $0 else { return }
                set.repsInReserve = rir
                set.rirLogged = true
                saveImmediately()
            }
        )
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: Space.xl) {
                if let setOrdinal {
                    Text("Set \(setOrdinal) of \(setCount)")
                        .panelLegend()
                }

                switch mode {
                case .reps:
                    VStack(alignment: .leading, spacing: Space.sm) {
                        // A bare value plus its unit explains itself for
                        // plain weight; added load and assistance keep
                        // their semantic noun, matching the hero.
                        if tracksResistance {
                            if loadMode != .external {
                                Text(loadMode.inputLabel)
                                    .panelLegend()
                            }
                            WeightScrubber(
                                canonicalWeight: weightBinding,
                                purpose: .strength,
                                label: loadMode.inputLabel,
                                pointsPerStep: 8,
                                valueFontSize: 96,
                                presentation: .bare,
                                allowsTypedEntry: true,
                                onScrubEnded: saveSettledScrub
                            )
                        }

                        HStack(alignment: .center, spacing: Space.sm) {
                            if tracksResistance {
                                Text("×")
                                    .font(Typography.statValue)
                                    .foregroundStyle(Ink.quaternary)
                                    .accessibilityHidden(true)
                            }
                            BareScrubber(
                                value: repsBinding,
                                range: RepCount.range,
                                step: 1,
                                pointsPerStep: 16,
                                fontSize: 46,
                                unit: "reps",
                                unitFontSize: 14,
                                numberColor: Ink.primary.opacity(Opacity.strong),
                                unitColor: Ink.tertiary,
                                accessibilityLabel: "Reps",
                                hitSlop: 18,
                                showsRail: true,
                                railClearance: 26,
                                typedEntry: .integer,
                                onScrubEnded: saveSettledScrub
                            )
                            Spacer(minLength: 0)
                        }
                    }

                    if modality == .dynamicStrength {
                        RIRSelector(value: rirBinding)
                    }

                case .duration:
                    VStack(alignment: .leading, spacing: Space.sm) {
                        Text(modality.durationLabel)
                            .panelLegend()
                        BareScrubber(
                            value: durationBinding,
                            range: DurationFormatter.loggedScrubRange,
                            step: durationStep,
                            pointsPerStep: 10,
                            fontSize: 96,
                            numberColor: Ink.primary,
                            formatter: { DurationFormatter.string($0) },
                            accessibilityLabel: modality.durationLabel,
                            fitsWidth: true,
                            hitSlop: 12,
                            showsRail: true,
                            typedEntry: .duration,
                            onScrubEnded: saveSettledScrub
                        )

                        if tracksResistance {
                            if loadMode != .external {
                                Text(loadMode.inputLabel)
                                    .panelLegend()
                                    .padding(.top, Space.sm)
                            }
                            HStack(alignment: .lastTextBaseline, spacing: Space.sm) {
                                Text(loadMode.inputOperatorSymbol)
                                    .font(Typography.statValue)
                                    .foregroundStyle(Ink.quaternary)
                                    .accessibilityHidden(true)
                                WeightScrubber(
                                    canonicalWeight: weightBinding,
                                    purpose: .strength,
                                    label: loadMode.inputLabel,
                                    pointsPerStep: 8,
                                    valueFontSize: 40,
                                    presentation: .bare,
                                    allowsTypedEntry: true,
                                    onScrubEnded: saveSettledScrub
                                )
                            }
                        }
                    }
                }

                if onDelete != nil {
                    deleteButton
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, Space.xxl)
            .padding(.bottom, Space.xxl)
            // Measure the hugged cluster BEFORE the fill frame below,
            // so the reading can never chase the detent it drives.
            .onGeometryChange(for: CGFloat.self) { proxy in
                proxy.size.height
            } action: { height in
                contentHeight = height
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            // Lifted off the panel: bright card tint over an opaque
            // black base, so the sheet reads as a surface floating
            // above the workout instead of more of the same black.
            .background(
                Surface.cardTintBright
                    .background(Surface.background)
                    .ignoresSafeArea()
            )
            .navigationTitle("Edit Set")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        cancelEdits()
                    }
                    .accessibilityIdentifier("editSetCancelButton")
                    .accessibilityHint("Restores the values from when you opened this set")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        Haptics.soft()
                        saveSettledScrub()
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .accessibilityIdentifier("editSetDoneButton")
                }
            }
        }
        .presentationDetents([.height(contentHeight + Self.navigationBarAllowance)])
        .presentationDragIndicator(.visible)
        .interactiveDismissDisabled(hasChanges)
        .onChange(of: scenePhase) { oldPhase, phase in
            if oldPhase == .active, phase != .active {
                saveSettledScrub()
            }
        }
        .onDisappear { saveSettledScrub() }
        .onAppear {
            normalizeUntrackedResistance()
            if original == nil {
                original = EditableValues(set)
            }
        }
        .alert("Delete this set?", isPresented: $isConfirmingDelete) {
            Button("Delete", role: .destructive) {
                deleteSet()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(deleteMessage)
        }
        .saveErrorAlert($saveError)
    }

    private var deleteButton: some View {
        Button(role: .destructive) {
            isConfirmingDelete = true
        } label: {
            Label("Delete set", systemImage: "trash")
                .font(Typography.sectionLabel)
                .frame(maxWidth: .infinity, minHeight: Space.tapMin)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        // The app's global tint would otherwise override the
        // destructive role's color.
        .foregroundStyle(.red)
        .accessibilityIdentifier("editSetDeleteButton")
    }

    /// Mirrors the long-press menu's confirmation copy.
    private var deleteMessage: String {
        let unit = WeightUnit(rawValue: unitRaw) ?? .lb
        guard let exercise = set.exercise else { return "This can't be undone." }
        return "\(exercise.setLabel(set, unit: unit)). This can't be undone."
    }

    private func cancelEdits() {
        if let original, hasChanges {
            original.apply(to: set)
            saveImmediately()
        } else {
            hasPendingChanges = false
        }
        dismiss()
    }

    private func deleteSet() {
        // The presenter removes the set; nothing in the sheet may save
        // it again on the way out.
        isDeleting = true
        hasPendingChanges = false
        onDelete?()
    }

    private func saveSettledScrub() {
        guard hasPendingChanges, !isDeleting else { return }
        if let onScrubEnded {
            onScrubEnded()
            hasPendingChanges = false
            return
        }
        persistLocalChanges()
    }

    private func saveImmediately() {
        if let onImmediateUpdate {
            onImmediateUpdate()
            hasPendingChanges = false
            return
        }
        hasPendingChanges = true
        persistLocalChanges()
    }

    private func persistLocalChanges() {
        do {
            try modelContext.saveOrRollback()
            hasPendingChanges = false
        } catch {
            hasPendingChanges = false
            saveError = SaveErrorBox(error, situation: .workout)
        }
    }

    private func normalizeUntrackedResistance() {
        guard !tracksResistance else { return }
        guard set.weight != 0 || set.plannedWeight != 0 else { return }
        set.weight = 0
        set.plannedWeight = 0
        saveImmediately()
    }
}

#Preview {
    EditSetSheet(set: WorkoutSet(weight: 135, reps: 8, isCompleted: true))
        .preferredColorScheme(.dark)
}
