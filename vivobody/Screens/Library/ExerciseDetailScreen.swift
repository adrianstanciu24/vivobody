//  ExerciseDetailScreen.swift
//  Exercise anatomy and instructions are independent of the user's performance history.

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
    @State var isEditingOneRepMax: Bool = false
    @State private var showsMovement = false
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
        let screen = detailScrollView(readModel: readModel)
            .navigationTitle(item.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbarContent }
            .safeAreaBar(edge: .bottom) {
                bottomBar
            }
        presentations(on: screen, readModel: readModel)
    }

    // MARK: - Layout

    @State private var selectedMuscle: Muscle?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private func detailScrollView(readModel: ExerciseDetailReadModel) -> some View {
        let involvement = item.muscleInvolvement
        return ScrollViewReader { proxy in
            ScrollView(.vertical) {
                VStack(alignment: .leading, spacing: Space.lg) {
                    if involvement.contributions.contains(where: \.muscle.isVisualized) {
                        ExercisePortrait(involvement: involvement, compact: !allowsComparison, selected: $selectedMuscle)
                            .id("exercise-portrait")
                    }
                    ExerciseHeroHeader(
                        name: readModel.exercise.name,
                        modality: readModel.exercise.modality,
                        equipment: item.equipment
                    )
                    .onScrollVisibilityChange(threshold: 0.1) { visible in
                        showsInlineTitle = !visible
                    }
                    ExerciseDetailAnatomySection(
                        involvement: involvement,
                        selected: $selectedMuscle
                    )
                    instructionsLink
                    if sessionAnalytics?.hasCoreReports == false {
                        VStack(alignment: .leading, spacing: Space.sm) {
                            InstrumentLoading(label: "Reading history")
                            if allowsComparison {
                                VStack(spacing: Space.sm) {
                                    LabeledContent("Last workout", value: "—")
                                    LabeledContent("Personal best", value: "—")
                                    Text("View progress").frame(maxWidth: .infinity, minHeight: Space.tapMin, alignment: .leading)
                                }
                                .font(Typography.headline)
                                .redacted(reason: .placeholder)
                                .accessibilityHidden(true)
                            }
                        }
                    } else {
                        ExerciseDetailPerformanceSection(readModel: readModel, unit: unit, compact: !allowsComparison)
                    }
                    SimilarExercises(item: item, allowsComparison: allowsComparison, onPickAndDismiss: onPickAndDismiss)
                }
                .padding(.bottom, Space.xxl)
                .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
            }
            .contentMargins(.horizontal, Space.gutter, for: .scrollContent)
            .scrollBounceBehavior(.basedOnSize, axes: .vertical)
            .onChange(of: selectedMuscle) { _, muscle in
                if muscle != nil {
                    withAnimation(reduceMotion ? nil : .smooth) {
                        proxy.scrollTo("exercise-portrait", anchor: .top)
                    }
                }
            }
        }
        .screenBackground()
        .scrollEdgeEffectStyle(.soft, for: .bottom)
    }

    private var bottomBar: some View {
        ExerciseDetailBottomBar(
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
            Section("Exercise settings") {
                Button {
                    editorTarget = .edit(item)
                } label: {
                    Label(ExerciseCatalogActionCopy.editTitle(for: item), systemImage: "pencil")
                }
                if item.modality.supportsEstimatedOneRepMax(for: item.trackingMode, loadMode: item.loadMode) {
                    Button {
                        isEditingOneRepMax = true
                    } label: {
                        Label("Edit tested 1RM", systemImage: "scalemass")
                    }
                }
                Button {
                    showsMovement = true
                } label: {
                    Label("Movement details", systemImage: "figure.strengthtraining.traditional")
                }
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
            .sheet(isPresented: $showsMovement) {
                NavigationStack {
                    ScrollView {
                        MovementClassificationCard(
                            mechanic: item.mechanic,
                            movementLabel: item.movementLabel,
                            trainingRole: item.trainingRole,
                            planes: item.planes,
                            laterality: item.laterality
                        )
                        .padding(Space.gutter)
                    }
                    .screenBackground()
                    .navigationTitle("Movement details")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Done") { showsMovement = false }
                        }
                    }
                }
                .presentationDetents([.medium, .large])
            }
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
    func startComparison() {
        guard allowsComparison else { return }
        Haptics.soft()
        isPickingComparison = true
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

private struct SimilarExercises: View {
    let item: ExerciseCatalogItem
    let allowsComparison: Bool
    let onPickAndDismiss: ((ExerciseCatalogItem) -> Void)?

    @Query private var catalog: [ExerciseCatalogItem]

    var body: some View {
        let matches = ExerciseSubstitution.rank(anchor: item, candidates: catalog, limit: 4).map(\.candidate)
        if !matches.isEmpty {
            VStack(alignment: .leading, spacing: Space.md) {
                Text("SIMILAR EXERCISES")
                    .font(Typography.metricUnit)
                    .tracking(1.4)
                    .foregroundStyle(Ink.secondary)
                ScrollView(.horizontal) {
                    HStack(alignment: .top, spacing: Space.lg) {
                        ForEach(matches) { match in
                            NavigationLink {
                                ExerciseDetailScreen(item: match, allowsComparison: allowsComparison,
                                                     onPickAndDismiss: onPickAndDismiss)
                            } label: {
                                VStack(alignment: .leading, spacing: Space.sm) {
                                    Divider()
                                    HStack {
                                        Text(match.equipment.displayName)
                                            .font(Typography.caption)
                                            .foregroundStyle(Ink.secondary)
                                        Spacer()
                                        Image(systemName: "arrow.up.right").foregroundStyle(Tint.primaryText)
                                    }
                                    Text(match.name)
                                        .font(Typography.sectionHeading)
                                        .foregroundStyle(Ink.primary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                .containerRelativeFrame(.horizontal) { width, _ in min(260, width * 0.58) }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .scrollTargetLayout()
                }
                .scrollIndicators(.hidden)
                .scrollTargetBehavior(.viewAligned)
            }
        }
    }
}
