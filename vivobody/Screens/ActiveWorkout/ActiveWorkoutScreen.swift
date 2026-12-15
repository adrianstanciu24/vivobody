//
//  ActiveWorkoutScreen.swift
//  vivobody
//
//  The first real composition. SwipePager hosting one
//  ActiveExerciseCard per exercise; rest-timer overlay above when the
//  session is in a rest interval. The screen owns its WorkoutSession
//  via @State so preview reload doesn't destroy progress mid-tap.
//
//  Open this file in Xcode's canvas and interact directly — adjust
//  weight, tap a set, watch the timer take over, pull to skip, swipe
//  to the next exercise.
//

import SwiftData
import SwiftUI
import VivoKit

struct ActiveWorkoutScreen: View {
    @State private var sculpture = WorkoutSculpture()
    @State var session: WorkoutSession

    /// True when an archived workout is open for changes: no rest timer,
    /// no records, and Done closes the editor instead of finishing.
    let isEditingArchive: Bool

    /// Used only to prime the shared history summary if its background
    /// build has not finished when the user adds an exercise.
    @Environment(\.modelContext) var modelContext
    @Environment(\.sessionAnalytics) var sessionAnalytics
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.appDisplayLayout) var displayLayout

    /// Optional archive callback. Wired to the Summary card's finish
    /// button — that's the canonical "workout is over, save it"
    /// path. Reachable by swiping past the last exercise.
    /// Minimizing the screen (so the user can browse other tabs
    /// while their workout continues) is handled by the sheet's
    /// grabber + drag-down gesture; no screen-wide drag-to-minimize
    /// because vertical-drag controls (BareScrubber) would
    /// conflict.
    private let onDismiss: (() -> Void)?

    /// Optional discard callback. When provided, the top-bar X button
    /// appears. Tapping it shows an end-workout confirmation; logged workouts
    /// can be finished early, while empty workouts only discard.
    /// Distinct from `onDismiss`, which archives.
    private let onDiscard: (() -> Void)?

    /// Returns the workout to the tabs. When provided, the top bar shows a
    /// minimize control; a sheet relies on its grabber instead.
    let onMinimize: (() -> Void)?

    /// AppRoot wires these to WorkoutSessionController, the only owner of
    /// session saves and their side effects. Nil in previews, which save nothing.
    private let onSessionUpdate: (() -> Void)?
    private let onScrubEnded: (() -> Void)?
    let onCompleteSet:
        ((ActiveSetCompletionRequest, ActiveSetCompletionMutation) -> ActiveSetCompletionResult)?
    private let onReplaceExercise:
        ((UUID, ExerciseCatalogItem) -> ExerciseSubstitutionCommit)?
    /// Commits an exercise removal through the session controller;
    /// returns false when nothing changed. Nil hides the menu action.
    let onRemoveExercise: ((UUID) -> Bool)?
    /// Un-completes a logged set through the session controller;
    /// arguments are the exercise and set IDs.
    private let onMarkSetNotDone: ((UUID, UUID) -> Bool)?

    /// Drives the end-workout confirmation.
    @State private var showDiscardConfirm: Bool = false

    /// Shown when the user tries to close an edit that leaves no logged set.
    @State private var showEmptyEditNotice: Bool = false

    /// The record the pending celebration replaced. It is not persisted, so
    /// a restored celebration shows without it.
    @State var prBaseline: PRCelebrationBaseline?

    /// Invalidates every visible scrubber before the workout sheet leaves
    /// or its session is archived/discarded.
    @State private var scrubCancellationID: Int = 0

    /// Drives the catalog picker for exercise adds. Legacy/external
    /// empty drafts initialize it as presented instead of showing a
    /// separate empty-workout screen.
    @State var showAddExercisePicker: Bool = false

    /// Value snapshot for the nested replacement sheet. It deliberately
    /// retains no live Exercise reference because a successful commit deletes
    /// that model before the sheet finishes dismissing.
    @State private var substitutionTarget: ExerciseSubstitutionTarget?

    /// The exercise a picked catalog item will be inserted after and
    /// linked with. Drives the superset-partner picker sheet.
    @State var supersetPartnerAnchor: SupersetPartnerAnchor?

    /// When non-nil, the removal confirmation alert is shown for an
    /// exercise that already has logged sets.
    @State var removalTarget: ExerciseRemovalTarget?

    @AppStorage(SettingsKey.weightUnit)
    private var unitRaw: String = SettingsDefaults.weightUnit

    var unit: WeightUnit {
        WeightUnit(rawValue: unitRaw) ?? .lb
    }

    init(
        session: WorkoutSession = .sample,
        isEditingArchive: Bool = false,
        onDismiss: (() -> Void)? = nil,
        onDiscard: (() -> Void)? = nil,
        onMinimize: (() -> Void)? = nil,
        onSessionUpdate: (() -> Void)? = nil,
        onScrubEnded: (() -> Void)? = nil,
        onCompleteSet:
        ((ActiveSetCompletionRequest, ActiveSetCompletionMutation) -> ActiveSetCompletionResult)? = nil,
        onReplaceExercise:
        ((UUID, ExerciseCatalogItem) -> ExerciseSubstitutionCommit)? = nil,
        onRemoveExercise: ((UUID) -> Bool)? = nil,
        onMarkSetNotDone: ((UUID, UUID) -> Bool)? = nil
    ) {
        _session = State(wrappedValue: session)
        self.isEditingArchive = isEditingArchive
        _showAddExercisePicker = State(
            initialValue: session.orderedExercises.isEmpty
        )
        self.onDismiss = onDismiss
        self.onDiscard = onDiscard
        self.onMinimize = onMinimize
        self.onSessionUpdate = onSessionUpdate
        self.onScrubEnded = onScrubEnded
        self.onCompleteSet = onCompleteSet
        self.onReplaceExercise = onReplaceExercise
        self.onRemoveExercise = onRemoveExercise
        self.onMarkSetNotDone = onMarkSetNotDone
    }

    var body: some View {
        // Always read, so the split and the column share one view identity
        // and a layout change keeps every card's sheets and state.
        GeometryReader { viewport in
            content(lanes: lanes(in: viewport))
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: session.isResting)
        // While a PR celebration is on screen, lock the sheet's
        // drag-to-dismiss. Otherwise an accidental downward swipe
        // (muscle memory from skipping the rest timer) collapses the
        // entire workout to the mini-bar mid-ceremony.
        .interactiveDismissDisabled(
            session.pendingPRValue != nil || showDiscardConfirm
                || (isEditingArchive && session.totalSets == 0)
        )
        .onAppear { Haptics.prepare() }
        .onDisappear { finishScrubbing() }
        .onChange(of: session.activeExerciseIndex) { _, _ in
            saveActiveSessionChanges()
        }
        .sheet(
            isPresented: $showAddExercisePicker,
            onDismiss: discardIfStillEmpty
        ) {
            ExercisePickerSheet(
                purpose: .addToActiveWorkout,
                onPick: appendExercise
            )
        }
        .sheet(item: $substitutionTarget) { target in
            ExerciseSubstitutionSheet(
                target: target,
                onReplace: { item in replaceExercise(target, with: item) }
            )
            .id(target.id)
        }
        .sheet(item: $supersetPartnerAnchor) { anchor in
            ExercisePickerSheet(
                purpose: .addToActiveWorkout,
                onPick: { item in insertSupersetPartner(after: anchor.id, from: item) }
            )
        }
        .alert(
            "Remove this exercise?",
            isPresented: removalAlertBinding,
            presenting: removalTarget,
            actions: removalAlertActions(for:),
            message: removalAlertMessage(for:)
        )
        .alert("No sets logged", isPresented: $showEmptyEditNotice) {
            Button("Keep editing", role: .cancel) {}
        } message: {
            Text("Mark at least one set done to keep this workout. To remove it, delete it from History.")
        }
    }

    private func content(lanes: ActiveWorkoutLanes?) -> some View {
        ZStack {
            Surface.instrument.ignoresSafeArea()

            if !isEmpty {
                // On a wide window the rest scrim leaves the leading lane open
                // to touch. Accessibility still hides the whole pager: the
                // page's own outer setting would override hiding only the
                // covered lane.
                pager(lanes: lanes?.page)
                    .background {
                        if let exercise = activeExercise, !exercise.sets.isEmpty {
                            ExerciseExposure(
                                sculpture: sculpture, exercise: exercise,
                                visible: !isBlockingOverlayPresented,
                                finished: session.activeSet(for: exercise) == nil
                            )
                            .horizontallyPlaced(in: lanes?.viewportTrailing)
                            .transition(.identity)
                        }
                    }
                    .clipShape(PagerSideClip())
                    .safeAreaBar(edge: .top, spacing: 8) { topBar }
                    .safeAreaBar(edge: .bottom, spacing: Space.xs) {
                        bottomBar.horizontallyPlaced(in: lanes?.viewportTrailing)
                    }
                    .accessibilityHidden(isBlockingOverlayPresented)
            }

            if session.isResting {
                RestTimerOverlay(
                    session: session,
                    onMinimize: onMinimize,
                    onSessionUpdate: onSessionUpdate,
                    contentExtent: lanes?.viewportTrailing,
                    scrimLeadingEdge: lanes?.viewportSeam
                )
                .transition(.opacity)
                .zIndex(10)
                .accessibilityHidden(session.pendingPRValue != nil)
            }

            // Personal-record celebration. Sits at the highest zIndex
            // so it visually "owns" the screen for its brief moment.
            // Rest timer continues counting underneath; when the user
            // dismisses the celebration they re-emerge into rest
            // already in progress — no time stolen by the ceremony.
            PRCelebration(
                isPresented: prPresentationBinding,
                title: "Personal record",
                value: session.pendingPRValue ?? "",
                unit: session.pendingPRUnit,
                detail: session.pendingPRDetail,
                contentExtent: lanes?.viewportTrailing,
                baseline: prBaseline,
                baselineExtent: lanes?.viewportLeading
            )
            .zIndex(20)
        }
    }

    // MARK: - Mid-workout add

    /// Append a fresh Exercise from the catalog to the active
    /// session. The new exercise lands at the end (just before the
    /// Summary card).
    private func appendExercise(from item: ExerciseCatalogItem) {
        let wasEmpty = session.orderedExercises.isEmpty
        // Summary lives at index `count` (pages = count + 1); being
        // there means the add came from the Summary card.
        let fromSummary = session.activeExerciseIndex >= session.orderedExercises.count

        let newExercise = makeAddedExercise(
            from: item,
            sortOrder: session.exercises.count
        )
        session.exercises.append(newExercise)

        if wasEmpty || fromSummary || isEditingArchive {
            // Adding from the empty state or the Summary card: jump
            // straight to the freshly added exercise (now the last
            // card) so the user can start logging it without swiping
            // back.
            session.activeExerciseIndex = session.orderedExercises.count - 1
        }
        // An edit adds exercises to fill them in, so it opens the new
        // card too. Otherwise the add came from the top-bar chip
        // mid-exercise: leave the pager where it is — earlier indices
        // are unaffected by an append.
        saveActiveSessionChanges()
        Haptics.soft()
    }

    /// Build the exercise to append. Rather than a blunt "always 3
    /// sets" default, mirror the user's most recent logged version of
    /// this exercise — same number of sets, at the reps and weight
    /// they actually used. A first-time exercise falls back to the
    /// catalog defaults (3 sets at the catalog reps × weight). Either
    /// way the count is then adjustable in the card (+ / − a set).
    func makeAddedExercise(from item: ExerciseCatalogItem, sortOrder: Int) -> Exercise {
        let history = sessionAnalytics?.resolvedExerciseHistory(
            in: modelContext
        )
        let summary = history?[item.historyKey]
        return Exercise.fresh(
            from: item,
            history: summary,
            sortOrder: sortOrder
        )
    }

    /// Two-way binding for PRCelebration. When the user taps to
    /// dismiss, both pendingPR fields are cleared together —
    /// keeping them in lock-step is what lets `pendingPRValue != nil`
    /// be the single source of truth for "celebration is up."
    private var prPresentationBinding: Binding<Bool> {
        Binding(
            get: { session.pendingPRValue != nil },
            set: { newValue in
                if !newValue {
                    session.pendingPRValue = nil
                    session.pendingPRDetail = nil
                    session.pendingPRUnit = nil
                    prBaseline = nil
                }
            }
        )
    }

    // MARK: - Bars

    private var topBar: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(spacing: Space.xs) {
                    HStack(spacing: Space.sm) {
                        if onMinimize != nil {
                            minimizeButton
                        }
                        workoutTitle
                        Spacer(minLength: Space.sm)
                    }
                    if !isEmpty {
                        HStack(spacing: Space.sm) {
                            Spacer(minLength: Space.sm)
                            addButton
                            exerciseOptionsButton
                            sessionActionButton
                        }
                    }
                }
            } else {
                HStack(spacing: Space.xs) {
                    if onMinimize != nil {
                        minimizeButton
                    }
                    workoutTitle
                    Spacer(minLength: Space.sm)
                    if !isEmpty {
                        addButton
                    }
                    exerciseOptionsButton
                    sessionActionButton
                }
            }
        }
        // Pull the quiet workout label closer to the sheet's leading edge
        // while the action controls keep their existing trailing alignment.
        .padding(.leading, Space.md)
        .padding(.trailing, Space.gutter)
        .padding(.vertical, 8)
    }

    @ViewBuilder
    private var sessionActionButton: some View {
        if isEditingArchive {
            editDoneButton
        } else if onDiscard != nil {
            discardButton
        }
    }

    @ViewBuilder
    private var workoutTitle: some View {
        if isEditingArchive {
            Text("Editing workout")
                .sectionLabelStyle(Opacity.medium)
                .accessibilityAddTraits(.isHeader)
        } else {
            HStack(spacing: Space.sm) {
                InstrumentLamp()
                Text("ACTIVE")
                    .instrumentCaption()
                    .textCase(nil)
                    .accessibilityLabel("Active workout")
                    .accessibilityAddTraits(.isHeader)
                Text(timerInterval: min(session.startedAt, .now) ... Date.distantFuture, countsDown: false)
                    .font(.system(.footnote, design: .monospaced))
                    .foregroundStyle(Ink.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(maxWidth: dynamicTypeSize.isAccessibilitySize ? 130 : 76, alignment: .leading)
            }
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        }
    }

    private var addButton: some View {
        Button {
            Haptics.soft()
            showAddExercisePicker = true
        } label: {
            Image(systemName: "plus")
                .foregroundStyle(Ink.secondary)
                .frame(width: Space.tapMin, height: Space.tapMin)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Add an exercise")
    }

    @ViewBuilder
    private var exerciseOptionsButton: some View {
        if let exercise = activeExercise {
            let linked = session.isInSuperset(exercise)
            Menu {
                ExerciseOptionsMenuContent(
                    exercise: exercise,
                    session: session,
                    onReplace: onReplaceExercise == nil
                        ? nil
                        : { beginReplacement(of: exercise) },
                    onLinkWithNext: { linkWithNextExercise(exercise) },
                    onAddSupersetPartner: { beginAddingSupersetPartner(to: exercise) },
                    onUnlink: { unlinkFromSuperset(exercise) },
                    onRemove: canRemoveExercises
                        ? { beginRemoving(exercise) }
                        : nil
                )
            } label: {
                Image(systemName: "ellipsis")
                    .font(Typography.sectionHeading)
                    .foregroundStyle(linked ? Tint.primaryText : Ink.secondary)
                    .frame(width: 48, height: 32)
                    .coloredGlassControl(cornerRadius: Radius.pill)
                    .frame(minHeight: Space.tapMin)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Exercise options")
            .accessibilityIdentifier("activeExerciseOptionsButton")
        }
    }

    private var editDoneButton: some View {
        Button {
            Haptics.soft()
            finishEditing()
        } label: {
            Text("Done")
                .font(Typography.caption.weight(.semibold))
                .foregroundStyle(Ink.primary)
                .padding(.horizontal, Space.md)
                .frame(height: 32)
                .coloredGlassControl(cornerRadius: Radius.pill)
                .frame(minHeight: Space.tapMin)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Done editing")
        .accessibilityIdentifier("editWorkoutDoneButton")
    }

    /// Edits are already saved; closing only needs a workout worth keeping.
    private func finishEditing() {
        guard session.totalSets > 0 else {
            showEmptyEditNotice = true
            return
        }
        finishScrubbing(then: onDismiss)
    }

    private var discardButton: some View {
        Button {
            Haptics.caution()
            showDiscardConfirm = true
        } label: {
            Image(systemName: "xmark")
                .font(Typography.caption)
                .foregroundStyle(Ink.secondary)
                .frame(width: 26, height: 26)
                .coloredGlassControl(cornerRadius: Radius.pill)
                // Visual chip stays compact; outer frame +
                // contentShape expand the tap area to the 44pt HIG
                // minimum.
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(session.totalSets > 0 ? "End workout" : "Cancel workout")
        .accessibilityInputLabels([Text("End workout"), Text("End"), Text("Finish"), Text("Cancel workout"), Text("Cancel")])
        .accessibilityIdentifier("endWorkoutButton")
        .alert(endWorkoutAlertTitle, isPresented: $showDiscardConfirm) {
            if session.totalSets > 0 {
                Button("Finish workout") {
                    Haptics.soft()
                    finishScrubbing(then: onDismiss)
                }
            }
            Button(discardButtonTitle, role: .destructive) {
                Haptics.soft()
                finishScrubbing(then: onDiscard)
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(endWorkoutAlertMessage)
        }
    }

    // MARK: - Pager

    private func pager(lanes: DashboardLanes?) -> some View {
        let exercises = session.orderedExercises
        return SwipePager(
            selection: $session.activeExerciseIndex,
            count: exercises.count + 1,
            peekWidth: lanes == nil ? 0 : Self.pagerPeekWidth,
            spacing: lanes == nil ? 0 : Self.pagerSpacing
        ) { i in
            if i < exercises.count {
                ActiveExerciseCard(
                    exercise: exercises[i],
                    session: session,
                    onImmediateUpdate: onSessionUpdate,
                    onScrubEnded: onScrubEnded,
                    completionActions: activeSetCompletionActions,
                    onMarkSetNotDone: onMarkSetNotDone,
                    onReplaceRequested: onReplaceExercise == nil
                        ? nil
                        : { beginReplacement(of: exercises[i]) },
                    onAddSupersetPartnerRequested: {
                        beginAddingSupersetPartner(to: exercises[i])
                    },
                    onRemoveRequested: canRemoveExercises
                        ? { beginRemoving(exercises[i]) }
                        : nil,
                    onContinueRequested: continueWorkout(toPage:),
                    scrubCancellationID: scrubCancellationID,
                    lanes: lanes,
                    isEditingArchive: isEditingArchive
                )
                .id(exercises[i].id)
            } else {
                WorkoutSummaryCard(
                    session: session,
                    onDone: isEditingArchive ? finishEditing : { finishScrubbing(then: onDismiss) },
                    onFinishEarly: onDiscard == nil ? nil : { showDiscardConfirm = true },
                    onAddExercise: { showAddExercisePicker = true },
                    isEditing: isEditingArchive,
                    loadComparison: summaryLoadComparison,
                    lanes: lanes,
                    sculpture: isEditingArchive ? nil : sculpture
                )
            }
        }
        .frame(maxHeight: .infinity)
    }

    private var bottomBar: some View {
        PageDots(
            count: session.orderedExercises.count + 1,
            selection: $session.activeExerciseIndex,
            linkedRuns: SupersetGrouping.linkedRuns(in: session.orderedExercises)
        )
        .padding(.bottom, 4)
    }

    // MARK: - Derived

    private var isEmpty: Bool {
        session.orderedExercises.isEmpty
    }

    /// An edited workout keeps at least one exercise; emptying it would
    /// leave the editor with nothing to show and nothing to save.
    private var canRemoveExercises: Bool {
        onRemoveExercise != nil && !(isEditingArchive && session.exercises.count <= 1)
    }

    private var summaryLoadComparison: WorkoutLoadComparison? {
        guard session.isAllComplete, let sessionAnalytics else { return nil }
        return WorkoutLoadComparison.make(
            current: WorkoutLoadTrace(session: session),
            baseline: sessionAnalytics.workoutLoadBaseline
        )
    }

    private var activeExercise: Exercise? {
        let exercises = session.orderedExercises
        guard exercises.indices.contains(session.activeExerciseIndex) else {
            return nil
        }
        return exercises[session.activeExerciseIndex]
    }

    private var isBlockingOverlayPresented: Bool {
        session.isResting || session.pendingPRValue != nil
    }

    private var endWorkoutAlertTitle: String {
        session.totalSets == 0 ? "Discard workout?" : "End workout?"
    }

    private var endWorkoutAlertMessage: String {
        let count = session.totalSets
        if count == 0 {
            return "No sets are logged. Discard removes this workout."
        }
        return "Finish saves \(loggedSetsPhrase) to History. Discard deletes \(count == 1 ? "it" : "them")."
    }

    private var discardButtonTitle: String {
        session.totalSets == 0 ? "Discard workout" : "Discard \(loggedSetsPhrase)"
    }

    private var loggedSetsPhrase: String {
        session.totalSets == 1 ? "1 set" : "\(session.totalSets) sets"
    }

    /// Empty drafts can only come from legacy restoration or an
    /// external start action. They open the picker immediately; if
    /// the picker is cancelled, close the unused draft rather than
    /// exposing a second empty-workout screen.
    private func discardIfStillEmpty() {
        if isEmpty, !isEditingArchive {
            finishScrubbing(then: onDiscard)
        }
    }

    private func beginReplacement(of exercise: Exercise) {
        guard onReplaceExercise != nil else { return }
        finishScrubbing()
        showAddExercisePicker = false
        substitutionTarget = ExerciseSubstitutionTarget(exercise)
    }

    private func replaceExercise(
        _ target: ExerciseSubstitutionTarget,
        with item: ExerciseCatalogItem
    ) -> ExerciseSubstitutionCommit {
        guard let onReplaceExercise else {
            return ExerciseSubstitutionCommit(
                result: .blocked(.persistenceUnavailable),
                saveError: nil
            )
        }
        return onReplaceExercise(target.id, item)
    }

    private func linkWithNextExercise(_ exercise: Exercise) {
        let exercises = session.orderedExercises
        guard let index = exercises.firstIndex(where: { $0.id == exercise.id }),
              index + 1 < exercises.count
        else { return }
        SupersetGrouping.linkSeam(at: index, in: exercises)
        saveActiveSessionChanges()
        Haptics.soft()
    }

    private func unlinkFromSuperset(_ exercise: Exercise) {
        SupersetGrouping.unlink(exercise, in: session.orderedExercises)
        saveActiveSessionChanges()
        Haptics.soft()
    }

    /// Invalidate all child coast tasks before a lifecycle transition. A
    /// minimize/disappear flushes here; archive saves the same in-memory
    /// values itself, while discard intentionally throws them away.
    func finishScrubbing(then action: (() -> Void)? = nil) {
        scrubCancellationID &+= 1
        if let action {
            action()
        } else {
            onScrubEnded?()
        }
    }

    func saveActiveSessionChanges() {
        onSessionUpdate?()
    }
}

#Preview("Active Workout") {
    ActiveWorkoutScreen()
        .preferredColorScheme(.dark)
}

#Preview("Mid-session") {
    let session = WorkoutSession.sample
    // Pre-complete some sets so the layout shows mixed states.
    if let first = session.orderedExercises.first {
        let setsInOrder = first.orderedSets
        if setsInOrder.count >= 2 {
            setsInOrder[0].isCompleted = true
            setsInOrder[1].isCompleted = true
        }
    }
    return ActiveWorkoutScreen(session: session)
        .preferredColorScheme(.dark)
}
