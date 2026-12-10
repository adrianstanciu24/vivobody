//
//  ExerciseDetailScreen.swift
//  vivobody
//
//  Drill-down view for an ExerciseCatalogItem. Reached by tapping
//  a row in the ExercisePickerSheet — replaces the previous "tap =
//  immediate pick" behavior with "tap = explore, then commit via
//  CTA at the bottom." Long-press on the picker row preserves quick
//  ownership-aware catalog actions. The toolbar menu offers the same
//  actions: bundled exercises expose
//  defaults, duplication, and hiding, while custom exercises expose editing
//  and deletion.
//  Comparison is entered through the toolbar menu and opens a "Compare With"
//  picker, then a comparison sheet. The active-workout
//  add host suppresses comparison so logging stays focused.
//  In the free version the Week, Chart, Rhythm, and stamina instruments sit
//  frozen beneath Liquid Glass and comparison opens the local paywall. The
//  numeric stats stay free, and the live-workout host never offers a purchase.
//
//  Surfaces (when data exists):
//    • Hero    — orange modality eyebrow + exercise name, plus a
//                plateau / load-mode-aware readiness status pill;
//                the inline nav title stays hidden until this scrolls off
//    • Figure  — the staged anatomy model in a card under the hero text;
//                primary/secondary/stabilizer roles use distinct visual
//                intensities without changing development calculations
//    • Movement — how the lift moves: shared body illustrations of the
//                authored planes beside pattern / mechanic / planes /
//                laterality rows; absorbs the classification facts the
//                hero meta line once carried (now equipment-only)
//    • Steps   — a dedicated, numbered how-to screen built from the
//                catalog's authored movement instructions
//    • Stats   — a focal Best-set card (huge monospaced record numeral)
//                with a sessions / per-week / last-performed frequency
//                footer behind a hairline
//    • Load    — Bodyweight/assistance-only effective-load breakdown,
//                using the historical workout snapshot behind the record
//    • 1RM     — Dedicated, tappable tested-max row (dynamic strength
//                only). Estimated strength belongs to the trend curve;
//                this row stays an explicit user-entered measurement.
//    • Week    — per-muscle hard-set contribution over the trailing 7
//                days against each muscle's weekly band
//    • Rhythm  — median time between load increases + rhythm strip
//                (comparable-load lifts with ≥2 increases)
//    • Chart   — a bold estimated-strength trend instrument (including
//                its four-workout build-up state), plus Load / Volume
//                history modes, range chips, PR dots, and endpoint values
//    • Effort  — average RIR + progression verdict (dynamic strength
//                only, gated on having ≥3 logged RIR readings)
//    • Recents — Last 5 sessions, top set + date + PR flag
//    • CTA     — "+ Add to workout" pinned to the bottom safe area
//
//  Empty-state behavior: when the user has never logged this
//  exercise, the stats row shows em-dashes while an eligible strength
//  exercise still shows the dormant trend card so the user can see what
//  their next workouts will unlock. Other history sections stay hidden.
//  The rest of the screen still functions (CTA, edit/duplicate/delete).
//

import SwiftData
import SwiftUI
import VivoKit

struct ExerciseDetailScreen: View {
    /// The catalog item this screen is exploring. Held as a let —
    /// SwiftData @Model observation handles updates when the editor
    /// sheet mutates the underlying record.
    let item: ExerciseCatalogItem

    /// False only when this detail is hosted by the active-workout
    /// add flow. Long-form catalog comparison stays outside the live session.
    let allowsComparison: Bool

    /// Bundles the picker's `onPick(item)` + its own `dismiss()` into
    /// a single closure. Nil hides the bottom CTA entirely — useful
    /// when the detail is reached from a non-picking context (future
    /// surfaces like a standalone "Library" tab).
    let onPickAndDismiss: ((ExerciseCatalogItem) -> Void)?

    /// Runs after a committed delete or hide instead of `dismiss()`, for a
    /// host whose detail is a column root rather than a pushed screen.
    let onRemoved: (() -> Void)?

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.sessionAnalytics) var sessionAnalytics

    /// Optional so previews without the app root still build; nil renders unlocked.
    @Environment(ProStore.self) private var pro: ProStore?

    /// Current bodyweight is used only for an unlogged catalog default.
    /// Historical points carry their own session snapshots.
    @Query
    var bodyWeightEntries: [BodyWeightEntry]

    @AppStorage(SettingsKey.weightUnit)
    var unitRaw: String = SettingsDefaults.weightUnit

    var unit: WeightUnit {
        WeightUnit(rawValue: unitRaw) ?? .lb
    }

    var currentBodyweight: Double {
        bodyWeightEntries.first?.weight
            ?? ExerciseLoad.unknownBodyweight
    }

    /// Only bundled exercises offer duplication — a custom entry is
    /// already fully editable in place.
    private var canDuplicateAsCustom: Bool {
        item.catalogID != nil && !item.isUserCreated
    }

    init(
        item: ExerciseCatalogItem,
        allowsComparison: Bool = true,
        onRemoved: (() -> Void)? = nil,
        onPickAndDismiss: ((ExerciseCatalogItem) -> Void)?
    ) {
        self.item = item
        self.allowsComparison = allowsComparison
        self.onRemoved = onRemoved
        self.onPickAndDismiss = onPickAndDismiss

        var latestBodyweight = FetchDescriptor<BodyWeightEntry>(
            predicate: #Predicate { $0.weight > 0 },
            sortBy: [SortDescriptor(\.date, order: .reverse)]
        )
        latestBodyweight.fetchLimit = 1
        _bodyWeightEntries = Query(latestBodyweight)
    }

    @State private var editorTarget: CatalogEditorTarget?
    @State private var isConfirmingDelete: Bool = false
    /// Comparison flow state: the "Compare With" picker, the row the
    /// user tapped there, and the picked target once the picker sheet
    /// has fully dismissed (chained in `onDismiss` so the comparison
    /// sheet never presents over a dismissing sheet).
    @State private var isPickingComparison: Bool = false
    @State private var pendingComparisonTarget: ExerciseCatalogItem? = nil
    @State private var comparisonTarget: ExerciseCatalogItem? = nil
    /// Local because this screen can live inside other sheets (Spotlight
    /// detail, exercise picker), above which the app-root paywall can't present.
    @State private var isPaywallPresented: Bool = false
    @State var isEditingOneRepMax: Bool = false
    @State var range: ExerciseDetailChartRange = .all
    @State var chartMetric: ExerciseDetailChartMetric = .weight
    @State private var saveError: SaveErrorBox? = nil
    /// Drives the inline nav title's fade: the hero owns the name at
    /// rest, so the bar only claims it once the hero has scrolled under.
    @State private var showsInlineTitle: Bool = false

    var body: some View {
        let cachedReports = sessionAnalytics?.exerciseDetailCachedReports() ?? .empty
        let readModel = ExerciseDetailReadModel.make(
            item: item,
            cached: cachedReports,
            unit: unit,
            currentBodyweight: currentBodyweight
        )
        let isProLocked = pro.map { !$0.isUnlocked } ?? false
        let unlockAction: (() -> Void)? = allowsComparison ? { requestUnlock() } : nil
        let showsUnlock = isProLocked && allowsComparison && (
            readModel.hasHistory
                || readModel.exercise.supportsEstimatedOneRepMax
                || readModel.cadence != nil
                || readModel.weeklyVolume != nil
        )
        let screen = detailScrollView(
            readModel: readModel,
            isProLocked: isProLocked,
            unlockAction: unlockAction
        )
        .navigationTitle(item.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { toolbarContent }
        .safeAreaBar(edge: .bottom) {
            bottomBar(showsUnlock: showsUnlock)
        }
        presentations(on: screen, readModel: readModel)
    }

    // MARK: - Layout

    private func detailScrollView(
        readModel: ExerciseDetailReadModel,
        isProLocked: Bool,
        unlockAction: (() -> Void)?
    ) -> some View {
        ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: Space.xxl) {
                overviewSections(readModel: readModel)
                historySections(
                    readModel: readModel,
                    isProLocked: isProLocked,
                    unlockAction: unlockAction
                )
            }
            .padding(.top, 8)
            .padding(.bottom, Space.xxl)
            // Keep intrinsically wide detail sections from expanding the
            // scroll content and turning this vertical screen into a
            // horizontally pannable canvas. The zero minimum holds the
            // content to the offered width. containerRelativeFrame could
            // keep the narrower width of a push's first layout pass.
            .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
        }
        .contentMargins(.horizontal, Space.gutter, for: .scrollContent)
        .scrollBounceBehavior(.basedOnSize, axes: .vertical)
        .onScrollGeometryChange(
            for: CGFloat.self,
            of: { $0.contentOffset.y + $0.contentInsets.top }
        ) { _, offset in
            let show = offset > 56
            guard show != showsInlineTitle else { return }
            withAnimation(.smooth(duration: 0.2)) {
                showsInlineTitle = show
            }
        }
        .screenBackground()
        .scrollEdgeEffectStyle(.soft, for: .bottom)
    }

    /// What the exercise is and how it moves, plus the record numbers.
    @ViewBuilder
    private func overviewSections(readModel: ExerciseDetailReadModel) -> some View {
        ExerciseHeroHeader(
            name: readModel.exercise.name,
            modality: readModel.exercise.modality,
            supportsEstimatedOneRepMax: readModel.exercise.supportsEstimatedOneRepMax,
            plateauStatus: readModel.plateauStatus,
            readinessAction: readModel.effort?.verdict.progressionAction(
                for: readModel.exercise.loadMode
            )
        )
        ExerciseDetailAnatomySection(
            exerciseName: readModel.exercise.name,
            involvement: item.muscleInvolvement
        )
        MovementClassificationCard(
            mechanic: item.mechanic,
            movementLabel: item.movementLabel,
            trainingRole: item.trainingRole,
            planes: item.planes,
            laterality: item.laterality
        )
        instructionsLink
        ExerciseBestHeroCard(
            bestSet: readModel.bestSet,
            frequency: readModel.frequency
        )
        if readModel.effectiveLoad != nil
            || readModel.exercise.supportsEstimatedOneRepMax
        {
            ExerciseDetailPerformanceSection(
                effectiveLoad: readModel.effectiveLoad,
                measuredOneRepMax: readModel.exercise.measuredOneRepMax,
                supportsEstimatedOneRepMax: readModel.exercise.supportsEstimatedOneRepMax,
                unit: unit,
                onEditOneRepMax: { isEditingOneRepMax = true }
            )
        }
    }

    /// Training history instruments, some of them Pro-locked.
    @ViewBuilder
    private func historySections(
        readModel: ExerciseDetailReadModel,
        isProLocked: Bool,
        unlockAction: (() -> Void)?
    ) -> some View {
        ExerciseDetailWeeklyVolumeSection(
            volume: readModel.weeklyVolume,
            isLocked: isProLocked,
            onUnlock: unlockAction
        )
        ExerciseDetailProgressSection(
            readModel: readModel,
            unit: unit,
            selectedMetric: $chartMetric,
            selectedRange: $range,
            isLocked: isProLocked,
            onUnlock: unlockAction
        )
        ExerciseDetailRhythmSection(
            cadence: readModel.cadence,
            now: readModel.now,
            isLocked: isProLocked,
            onUnlock: unlockAction
        )
        ExerciseDetailEffortSection(effort: readModel.effort)
        if allowsComparison {
            ExerciseStaminaSection(
                report: readModel.stamina,
                isLocked: isProLocked,
                onUnlock: unlockAction
            )
        }
        if readModel.hasHistory {
            ExerciseDetailRecentSessionsSection(
                rows: readModel.recentSessions
            )
        }
    }

    private func bottomBar(showsUnlock: Bool) -> some View {
        ExerciseDetailBottomBar(
            onUnlock: showsUnlock ? { requestUnlock() } : nil,
            price: pro?.displayPrice,
            onAddToWorkout: onPickAndDismiss.map { action in
                {
                    Haptics.thunk()
                    action(item)
                }
            }
        )
    }

    // MARK: - Toolbar

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .principal) {
            Text(item.name)
                .font(Typography.headline)
                .foregroundStyle(Ink.primary)
                .lineLimit(1)
                .opacity(showsInlineTitle ? 1 : 0)
                .accessibilityHidden(!showsInlineTitle)
        }
        ToolbarItem(placement: .topBarTrailing) {
            Button {
                toggleFavorite()
            } label: {
                Image(systemName: item.isFavorite ? "star.fill" : "star")
                    .font(Typography.headline)
                    .foregroundStyle(item.isFavorite ? Tint.primaryText : Ink.secondary)
            }
            .accessibilityLabel(item.isFavorite ? "Remove from favorites" : "Add to favorites")
        }
        ToolbarItem(placement: .topBarTrailing) {
            moreOptionsMenu
        }
    }

    private var moreOptionsMenu: some View {
        Menu {
            if allowsComparison {
                Button {
                    startComparison()
                } label: {
                    Label(
                        "Compare with Another Exercise",
                        systemImage: "arrow.left.arrow.right"
                    )
                }
            }
            Button {
                editorTarget = .edit(item)
            } label: {
                Label(
                    ExerciseCatalogActionCopy.editTitle(for: item),
                    systemImage: "pencil"
                )
            }
            if canDuplicateAsCustom {
                Button {
                    editorTarget = .duplicate(item)
                } label: {
                    Label("Duplicate as Custom", systemImage: "plus.square.on.square")
                }
            }
            Button(role: .destructive) {
                isConfirmingDelete = true
            } label: {
                Label(
                    ExerciseCatalogActionCopy.removalTitle(for: item),
                    systemImage: item.isUserCreated ? "trash" : "eye.slash"
                )
            }
        } label: {
            Image(systemName: "ellipsis.circle")
                .font(Typography.headline)
        }
        .accessibilityLabel("More options")
    }

    // MARK: - Presentations

    /// Sheets and alerts, in their original presentation order.
    private func presentations(
        on content: some View,
        readModel: ExerciseDetailReadModel
    ) -> some View {
        content
            .sheet(item: $editorTarget) { target in
                CustomExerciseEditorSheet(target: target)
            }
            .sheet(
                isPresented: $isPickingComparison,
                onDismiss: openComparisonIfPicked
            ) {
                ExercisePickerSheet(
                    purpose: .compare(anchorID: item.id, anchorName: item.name),
                    onPick: { picked in
                        pendingComparisonTarget = picked
                    }
                )
            }
            .sheet(item: $comparisonTarget) { other in
                NavigationStack {
                    ExerciseComparisonScreen(anchor: item, other: other)
                }
                .presentationDragIndicator(.visible)
            }
            .sheet(isPresented: $isPaywallPresented) {
                if let pro {
                    PaywallSheet(pro: pro)
                }
            }
            .sheet(isPresented: $isEditingOneRepMax) {
                oneRepMaxEditor(readModel: readModel)
            }
            .alert(
                ExerciseCatalogActionCopy.removalConfirmationTitle(for: item),
                isPresented: $isConfirmingDelete
            ) {
                Button(
                    ExerciseCatalogActionCopy.removalConfirmationAction(for: item),
                    role: .destructive
                ) {
                    deleteAndDismiss()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text(ExerciseCatalogActionCopy.removalMessage(for: item))
            }
            .saveErrorAlert($saveError)
    }

    private func oneRepMaxEditor(readModel: ExerciseDetailReadModel) -> some View {
        OneRepMaxEditorSheet(
            initialValue: readModel.oneRepMaxSeed,
            hasMeasured: item.oneRepMax != nil,
            hasEstimate: readModel.estimatedOneRepMax != nil,
            onSave: { newValue in
                do {
                    try CatalogMutationBoundary(context: modelContext)
                        .setOneRepMax(newValue, on: item)
                } catch {
                    saveError = SaveErrorBox(error, situation: .exercise)
                }
            }
        )
    }

    // MARK: - Mutations

    /// The detail actions menu opens the picker outside a live workout.
    /// The free version gets the local paywall instead.
    func startComparison() {
        guard allowsComparison else { return }
        Haptics.soft()
        if pro?.isUnlocked ?? true {
            isPickingComparison = true
        } else {
            isPaywallPresented = true
        }
    }

    private func requestUnlock() {
        Haptics.soft()
        isPaywallPresented = true
    }

    /// The picker dismissed: a picked row chains into the comparison
    /// sheet, a cancel leaves no trace.
    private func openComparisonIfPicked() {
        guard let pendingComparisonTarget else { return }
        comparisonTarget = pendingComparisonTarget
        self.pendingComparisonTarget = nil
    }

    private func toggleFavorite() {
        do {
            try CatalogMutationBoundary(context: modelContext).toggleFavorite(item)
        } catch {
            saveError = SaveErrorBox(error, situation: .exercise)
            return
        }
        Haptics.tick()
    }

    /// Remove the catalog item, save, then dismiss the screen — the
    /// picker's @Query will refresh and the row disappears. Templates
    /// and history are unaffected (they copy values at pick-time and
    /// never reference catalog items directly).
    private func deleteAndDismiss() {
        do {
            try CatalogMutationBoundary(context: modelContext).delete(item)
        } catch {
            saveError = SaveErrorBox(error, situation: .deletion)
            return
        }
        Haptics.thunk()
        if let onRemoved {
            onRemoved()
        } else {
            dismiss()
        }
    }
}
