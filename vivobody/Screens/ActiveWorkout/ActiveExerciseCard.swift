//
//  ActiveExerciseCard.swift
//  vivobody
//
//  One page in the SwipePager — an exercise instrument built to be
//  read from arm's length in half a second. Identity, progress, and
//  adjustable working-set controls share an open, adaptive instrument field.
//
//  First-principles layout (top → bottom):
//    • Exercise name (the page's identity).
//    • Set position plus the set timeline, never mistakable for the
//      pager's page dots. Each logged set is a glass chip carrying its
//      "60 × 8" (tap to edit, long-press to mark not done or delete);
//      the current and pending sets are lamps.
//    • Configuration, the working weight/reps hero, and effort share
//      one aligned field, separated by quiet hairlines rather than a
//      container. Soft focus behind the working values gives them depth;
//      persistent rails sit directly beside each readout.
//    • A compact full-width verb button — "Complete set" / "Finish
//      exercise" — keeps the action clear without outweighing the values.
//      A flexible middle stage centers the available controls between
//      the fixed identity and thumb-reachable primary action, so an
//      omitted capability rebalances space instead of leaving a hole.
//
//  An exercise with no set left to do shows a ledger instead: a status
//  line, one full-width button per logged set (tap to edit), an Add set
//  row, and a Continue button that pages to the next unfinished exercise,
//  or to the summary when every set in the workout is logged.
//
//  On a wide window the column cuts once, between the configuration and
//  the working values: identity, set progress, and configuration lead;
//  the working values, effort, and the action trail, so effort stays with
//  the completion tap. A finished exercise leads with its identity and
//  status and trails with its sets and the Continue button.
//
//  Progress uses a filled chip versus outlined lamps as well as the shared
//  accent, so pending, current, and completed sets do not depend on hue
//  alone.
//
//  The card owns instrument presentation and tap-time scrub flushing. Set
//  completion crosses a typed coordinator boundary; analytics, persistence,
//  and pager routing remain with the parent screen and session controller.
//

import SwiftUI
import VivoKit

struct ActiveExerciseCard: View {
    let exercise: Exercise
    @Bindable var session: WorkoutSession

    /// Production persistence routes through the session-lifetime controller.
    var onImmediateUpdate: (() -> Void)? = nil
    var onScrubEnded: (() -> Void)? = nil
    var completionActions: ActiveSetCompletionActions? = nil
    /// Un-completes a logged set through the session controller, given the
    /// exercise and set IDs. Without it the card mutates the draft and saves
    /// through `onImmediateUpdate`.
    var onMarkSetNotDone: ((_ exerciseID: UUID, _ setID: UUID) -> Bool)? = nil
    var onReplaceRequested: (() -> Void)? = nil
    var onAddSupersetPartnerRequested: (() -> Void)? = nil
    var onRemoveRequested: (() -> Void)? = nil
    /// Pages to the destination a finished exercise's Continue button names.
    /// The parent screen owns the pager selection.
    var onContinueRequested: ((_ pageIndex: Int) -> Void)? = nil
    /// Parent-owned cancellation generation for archive/discard/minimize.
    var scrubCancellationID: Int = 0
    /// The page's two lanes on a wide window; nil keeps the phone column.
    var lanes: DashboardLanes? = nil
    /// True when the session is an archived workout open for changes, so a
    /// set finish time does not lock its values.
    var isEditingArchive: Bool = false

    @Environment(\.accessibilityReduceMotion) var reduceMotion
    @Environment(\.dynamicTypeSize) var dynamicTypeSize

    @AppStorage(SettingsKey.weightUnit)
    private var unitRaw: String = SettingsDefaults.weightUnit

    var unit: WeightUnit {
        WeightUnit(rawValue: unitRaw) ?? .lb
    }

    /// Owns only the cancelable acknowledgement and route timeline. Domain
    /// mutation and persistence remain outside the card.
    @State private var completionCoordinator = ActiveSetCompletionCoordinator()

    /// Semantic card actions invalidate coasting immediately rather than
    /// letting a flywheel mutate the set behind a completion or edit.
    @State private var localScrubCancellationID: Int = 0
    @State var hasPendingScrubChanges: Bool = false
    /// When non-nil, presents the EditSetSheet for that completed
    /// set. Driven by tapping a logged-set chip or ledger row; the sheet
    /// and the long-press menu both delete through `deleteSet`.
    @State var editingSet: WorkoutSet? = nil

    /// When non-nil, the destructive-confirmation alert is shown for
    /// that completed set.
    @State var deletingSet: WorkoutSet? = nil

    /// Per-exercise increment preference loaded from UserDefaults.
    /// Exercises without a catalog identity keep it for this card only.
    @State var sessionOnlyStep: Double? = nil
    @State var sessionOnlyDurationStep: Double? = nil

    @State private var pageHeight: CGFloat = 0

    var body: some View {
        Group {
            if let lanes {
                splitContent(lanes)
            } else if dynamicTypeSize.isAccessibilitySize {
                ScrollView(.vertical, showsIndicators: false) {
                    cardContent(expandsVertically: false)
                        .padding(.vertical, Space.sm)
                }
                .scrollBounceBehavior(.basedOnSize)
                // Keep enlarged controls above the pager's persistent page
                // indicator instead of letting the viewport sit underneath
                // that bottom safe-area bar.
                .padding(.bottom, Space.tapMin)
            } else {
                cardContent(expandsVertically: true)
            }
        }
        .environment(\.activeExerciseCardDensity, density)
        .onGeometryChange(for: CGFloat.self) { proxy in
            proxy.size.height
        } action: { height in
            pageHeight = height
        }
        .contentShape(Rectangle())
        .sheet(item: $editingSet) { set in
            EditSetSheet(
                set: set,
                onImmediateUpdate: onImmediateUpdate,
                onScrubEnded: onScrubEnded,
                onDelete: {
                    editingSet = nil
                    deleteSet(set)
                }
            )
        }
        .alert(
            "Delete this set?",
            isPresented: deleteAlertBinding,
            presenting: deletingSet
        ) { setToDelete in
            Button("Delete", role: .destructive) {
                deleteSet(setToDelete)
            }
            Button("Cancel", role: .cancel) {}
        } message: { setToDelete in
            Text("\(exercise.setLabel(setToDelete, unit: unit)). This can't be undone.")
        }
        .onAppear { loadStepPreferences() }
        .onDisappear { completionCoordinator.cancel() }
        .onChange(of: scrubCancellationID) { _, _ in
            completionCoordinator.cancel()
        }
    }

    /// Accessibility text sizes need a vertically scrollable instrument so
    /// the completion action can never be pushed below the sheet. At standard
    /// sizes this remains the fixed, glanceable panel described by the design
    /// principles.
    private func cardContent(expandsVertically: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            nameRow
                .powerOn(0, animated: isActive)

            if let ledger = cardInput.ledger {
                ledgerArea(ledger, scrolls: expandsVertically)
            } else {
                setPips
                    .padding(.top, Space.sm)
                    .powerOn(1, animated: isActive)

                instrumentArea(expandsVertically: expandsVertically)
            }

            actionArea
                .padding(.top, Space.md)
                .powerOn(showsRIRControl ? 4 : 3, animated: isActive)
        }
        .padding(.horizontal, Space.gutter)
        .frame(
            maxWidth: .infinity,
            maxHeight: expandsVertically ? .infinity : nil,
            alignment: .leading
        )
    }

    /// The lanes and the scrolling accessibility column have room to spare;
    /// only the fixed phone column packs tighter on a short page.
    var density: ActiveExerciseCardDensity {
        guard lanes == nil, !dynamicTypeSize.isAccessibilitySize else { return .regular }
        return ActiveExerciseCardDensity(pageHeight: pageHeight)
    }

    // MARK: - Scrub increments

    private func loadStepPreferences() {
        guard let itemID = exercise.catalogItemID else { return }
        let stored = ExerciseScrubStepStore.load(
            catalogID: exercise.catalogID,
            catalogItemID: itemID
        )
        if sessionOnlyStep == nil {
            sessionOnlyStep = stored.weight
        }
        if sessionOnlyDurationStep == nil {
            sessionOnlyDurationStep = stored.duration
        }
    }

    private func storeSteps(_ steps: ExerciseScrubSteps) {
        guard let itemID = exercise.catalogItemID else { return }
        ExerciseScrubStepStore.store(
            steps,
            catalogID: exercise.catalogID,
            catalogItemID: itemID
        )
    }

    /// Current duration scrub step for this exercise, in seconds.
    var durationStep: Double {
        DurationFormatter.resolvedStep(preferred: sessionOnlyDurationStep)
    }

    /// Persist a picked duration step. Unlike weight, the active time is not
    /// snapped onto the new grid: a logged 23s must not silently become 20s.
    func setDurationStep(_ step: Double) {
        sessionOnlyDurationStep = step
        storeSteps(ExerciseScrubSteps(duration: step))
    }

    /// Current scrub step for this exercise in display units.
    var weightStep: Double {
        unit.resolvedStrengthStep(preferred: sessionOnlyStep)
    }

    /// Persist a picked increment and snap the working weight onto
    /// the new grid.
    func setWeightStep(_ step: Double) {
        sessionOnlyStep = step
        storeSteps(ExerciseScrubSteps(weight: step))

        if session.activeSet(for: exercise) != nil {
            let display = WeightFormatter.toDisplay(displayedWeight, unit: unit)
            let snapped = (display / step).rounded() * step
            if snapped != display {
                session.updateActiveWeight(
                    for: exercise,
                    weight: WeightFormatter.toCanonical(snapped, unit: unit)
                )
            }
        }
        saveActiveSessionChanges()
    }

    // MARK: - Edit / delete plumbing

    private var deleteAlertBinding: Binding<Bool> {
        Binding(
            get: { deletingSet != nil },
            set: {
                if !$0 {
                    deletingSet = nil
                }
            }
        )
    }

    /// Append a fresh pending set, seeded from the current working
    /// set (or the last set, or the plan) so it lands at the weight
    /// and reps you're already using. Keeps `plannedSets` in step so
    /// every "of N" readout agrees.
    func addSet() {
        let seed = session.activeSet(for: exercise) ?? sets.last
        let newSet = WorkoutSet(
            weight: exercise.trackedWeight(seed?.weight ?? exercise.plannedWeight),
            reps: seed?.reps ?? exercise.plannedReps,
            duration: seed?.duration ?? exercise.plannedDuration,
            sortOrder: exercise.sets.count
        )
        withAnimation(reduceMotion ? nil : .spring(response: 0.4, dampingFraction: 0.85)) {
            exercise.sets.append(newSet)
        }
        exercise.plannedSets = exercise.sets.count
        saveActiveSessionChanges()
        Haptics.tick()
    }

    /// Remove a still-pending set (the count went too high). Never
    /// drops the last remaining set — an exercise needs at least one.
    func removeSet(_ set: WorkoutSet) {
        guard exercise.sets.count > 1,
              let idx = exercise.sets.firstIndex(where: { $0.id == set.id })
        else { return }
        withAnimation(reduceMotion ? nil : .spring(response: 0.4, dampingFraction: 0.85)) {
            _ = exercise.sets.remove(at: idx)
        }
        for (i, remaining) in exercise.orderedSets.enumerated() {
            remaining.sortOrder = i
        }
        exercise.plannedSets = exercise.sets.count
        saveActiveSessionChanges()
        Haptics.tick()
    }

    /// Remove a completed set from this exercise. The remaining sets'
    /// `sortOrder` is re-packed so indices in the UI stay 1..N.
    private func deleteSet(_ set: WorkoutSet) {
        guard let idx = exercise.sets.firstIndex(where: { $0.id == set.id }) else { return }
        exercise.sets.remove(at: idx)
        for (i, remaining) in exercise.orderedSets.enumerated() {
            remaining.sortOrder = i
        }
        exercise.plannedSets = exercise.sets.count
        saveActiveSessionChanges()
        Haptics.soft()
        deletingSet = nil
    }

    /// Return a completed set to the queue, keeping its values and the
    /// planned set count. Unlike delete, the set becomes current again.
    func markSetNotDone(_ set: WorkoutSet) {
        guard set.isCompleted else { return }
        completionCoordinator.cancel()
        let marked: Bool = withAnimation(
            reduceMotion ? nil : .spring(response: 0.4, dampingFraction: 0.85)
        ) {
            if let onMarkSetNotDone {
                return onMarkSetNotDone(exercise.id, set.id)
            }
            return session.markSetNotDone(set)
        }
        guard marked else { return }
        if onMarkSetNotDone == nil {
            saveActiveSessionChanges()
        } else {
            localScrubCancellationID &+= 1
            hasPendingScrubChanges = false
        }
        Haptics.soft()
    }

    // MARK: - Completion pipeline

    /// End any flywheel interaction and delegate a frozen tap-time request.
    /// The coordinator closes its input gate before this preparation closure
    /// invalidates coast and flushes the last visible detent.
    func handleSetToggle(_ set: WorkoutSet) {
        guard let actions = resolvedCompletionActions else { return }
        let cardActions = ActiveSetCompletionActions(
            commit: actions.commit,
            currentSelection: actions.currentSelection,
            applyRoute: actions.applyRoute,
            onCommitted: {
                actions.onCommitted()
                localScrubCancellationID &+= 1
                hasPendingScrubChanges = false
            }
        )
        completionCoordinator.start(
            setID: set.id,
            prepare: {
                localScrubCancellationID &+= 1
                activeScrubDidEnd()
                return completionIntent(for: set)
            },
            actions: cardActions
        )
    }

    private func completionIntent(for set: WorkoutSet) -> ActiveSetCompletionIntent {
        ActiveSetCompletionIntent(
            sessionID: session.id,
            exerciseID: exercise.id,
            setID: set.id,
            personalRecordCandidate: LivePersonalRecordCandidate(
                exerciseName: exercise.name,
                catalogItemID: exercise.catalogItemID,
                catalogID: exercise.catalogID,
                performanceSignature: exercise.performanceSignature,
                loadProfile: exercise.loadProfile,
                bodyweight: exercise.loadBodyweight,
                loggedWeight: exercise.trackedWeight(set.weight),
                repetitions: set.reps,
                duration: set.duration,
                priorInSessionPerformances: exercise.sets.compactMap {
                    exercise.strengthPerformance(for: $0)
                }
            )
        )
    }

    private var resolvedCompletionActions: ActiveSetCompletionActions? {
        if let completionActions {
            return completionActions
        }
        #if DEBUG
            return ActiveSetCompletionPreviewAdapter.actions(
                session: session,
                unit: unit,
                reduceMotion: reduceMotion
            )
        #else
            return nil
        #endif
    }

    func saveActiveSessionChanges() {
        localScrubCancellationID &+= 1
        hasPendingScrubChanges = false
        onImmediateUpdate?()
    }

    /// BareScrubber invokes this only after the drag and any coast settle.
    func activeScrubDidEnd() {
        guard hasPendingScrubChanges else { return }
        hasPendingScrubChanges = false
        if let onScrubEnded {
            onScrubEnded()
        } else {
            onImmediateUpdate?()
        }
    }

    var pendingCompletionSetID: UUID? {
        completionCoordinator.pendingSetID
    }

    var acceptsScrubInput: Bool {
        completionCoordinator.acceptsInput
    }

    /// A coast that settles after Finish must not write into the archived
    /// workout; an edited workout is archived from the start and stays open.
    var acceptsValueInput: Bool {
        acceptsScrubInput && (session.completedAt == nil || isEditingArchive)
    }

    /// One Equatable value covers parent lifecycle cancellation and local
    /// semantic actions without exposing BareScrubber task ownership.
    var effectiveScrubCancellationID: Int {
        scrubCancellationID &+ localScrubCancellationID
    }
}
