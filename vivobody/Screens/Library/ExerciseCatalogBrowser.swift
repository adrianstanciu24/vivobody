//
//  ExerciseCatalogBrowser.swift
//  vivobody
//
//  Shared catalog-browsing contract for Library and exercise pickers. It owns
//  the catalog query, cached history projection, filtering/search
//  snapshot, and persisted row actions while each surface keeps its own
//  navigation, layout, empty-state copy, and tap behavior.
//

import SwiftData
import SwiftUI
import VivoKit

/// Movement chips. Push and Pull follow the authored training role so
/// isolation work (curls, extensions) stays reachable; leg patterns have
/// no push/pull role, so they get their own compound-pattern chips.
enum CatalogMovementFilter: String, Hashable, CaseIterable {
    case push, pull, squat, hinge, lunge, olympicWeightlifting

    var displayName: String {
        switch self {
        case .push: "Push"
        case .pull: "Pull"
        case .squat: "Squat"
        case .hinge: "Hinge"
        case .lunge: "Lunge"
        case .olympicWeightlifting: OlympicWeightlifting.displayName
        }
    }

    func matches(_ item: ExerciseCatalogItem) -> Bool {
        switch self {
        case .push: item.trainingRole == .push
        case .pull: item.trainingRole == .pull
        case .squat: item.pattern == .squat
        case .hinge: item.pattern == .hinge
        case .lunge: item.pattern == .lunge
        case .olympicWeightlifting: OlympicWeightlifting.contains(item.catalogID)
        }
    }
}

/// One group of mutually exclusive chips. Groups combine with AND.
enum ExerciseCatalogFacet: Int, Hashable, CaseIterable, Comparable {
    case bodyPart, movement, direction, equipment, mechanic, laterality

    var title: String {
        switch self {
        case .bodyPart: "Body part"
        case .movement: "Movement"
        case .direction: "Direction"
        case .equipment: "Equipment"
        case .mechanic: "Type"
        case .laterality: "Sides"
        }
    }

    var options: [ExerciseCatalogFilterOption] {
        switch self {
        case .bodyPart: MuscleGroup.allCases.map { .bodyPart($0) }
        case .movement: CatalogMovementFilter.allCases.map { .movement($0) }
        case .direction: PushPullDirection.allCases.map { .direction($0) }
        case .equipment: Equipment.allCases.map { .equipment($0) }
        case .mechanic: Mechanic.allCases.map { .mechanic($0) }
        case .laterality: Laterality.allCases.map { .laterality($0) }
        }
    }

    static func < (lhs: Self, rhs: Self) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}

/// One chip inside a facet.
enum ExerciseCatalogFilterOption: Hashable {
    case bodyPart(MuscleGroup)
    case muscle(Muscle)
    case movement(CatalogMovementFilter)
    case direction(PushPullDirection)
    case equipment(Equipment)
    case mechanic(Mechanic)
    case laterality(Laterality)

    var facet: ExerciseCatalogFacet {
        switch self {
        case .bodyPart, .muscle: .bodyPart
        case .movement: .movement
        case .direction: .direction
        case .equipment: .equipment
        case .mechanic: .mechanic
        case .laterality: .laterality
        }
    }

    func matches(_ item: ExerciseCatalogItem) -> Bool {
        switch self {
        case let .bodyPart(group): item.group == group
        case let .muscle(muscle): item.role(for: muscle) != nil
        case let .movement(movement): movement.matches(item)
        case let .direction(direction): item.direction == direction
        case let .equipment(equipment): item.equipment == equipment
        case let .mechanic(mechanic): item.mechanic == mechanic
        case let .laterality(laterality): item.laterality == laterality
        }
    }

    var displayName: String {
        switch self {
        case let .bodyPart(group): group.displayName
        case let .muscle(muscle): muscle.displayName
        case let .movement(movement): movement.displayName
        case let .direction(direction): direction.displayName
        case let .equipment(equipment): equipment.displayName
        case let .mechanic(mechanic): mechanic.displayName
        case let .laterality(laterality): laterality.displayName
        }
    }

    var accessibilitySuffix: String {
        displayName.replacingOccurrences(of: " ", with: "")
    }
}

/// Combined catalog scope shared by Library and exercise pickers: an
/// optional Favorites toggle plus at most one chip per facet.
struct ExerciseCatalogFilter: Hashable {
    static let all = ExerciseCatalogFilter()

    var favoritesOnly = false
    private(set) var selections: [ExerciseCatalogFacet: ExerciseCatalogFilterOption] = [:]

    var muscle: Muscle? {
        guard case let .muscle(target) = selections[.bodyPart] else { return nil }
        return target
    }

    var isEmpty: Bool {
        !favoritesOnly && selections.isEmpty
    }

    func isSelected(_ option: ExerciseCatalogFilterOption) -> Bool {
        selections[option.facet] == option
    }

    /// Selects the option, replacing its facet's choice, or clears the
    /// facet when the option is already selected.
    mutating func toggle(_ option: ExerciseCatalogFilterOption) {
        selections[option.facet] = isSelected(option) ? nil : option
    }

    func matches(_ item: ExerciseCatalogItem) -> Bool {
        matches(item, ignoring: nil)
    }

    func matches(_ item: ExerciseCatalogItem, ignoring facet: ExerciseCatalogFacet?) -> Bool {
        if favoritesOnly, !item.isFavorite {
            return false
        }
        return selections.allSatisfy { key, option in
            key == facet || option.matches(item)
        }
    }

    /// "Favorites · Legs · Squat" in strip order; "All" when empty.
    var summary: String {
        var parts = favoritesOnly ? ["Favorites"] : []
        parts += selections.sorted { $0.key < $1.key }.map(\.value.displayName)
        return parts.isEmpty ? "All" : parts.joined(separator: " · ")
    }
}

/// The visible chips of one facet for the current selection.
struct ExerciseCatalogFilterGroup {
    let facet: ExerciseCatalogFacet
    let options: [ExerciseCatalogFilterOption]
}

/// Pure, render-ready projection of catalog items and personal history.
struct ExerciseCatalogBrowserSnapshot {
    struct Section {
        let group: MuscleGroup
        let items: [ExerciseCatalogItem]
    }

    let eligibleItems: [ExerciseCatalogItem]
    let searchResults: [ExerciseCatalogItem]
    /// The query as searched, set only when typo correction changed a
    /// word and the results are not empty.
    let searchCorrection: String?
    /// True when no item matches every query word and the results are
    /// the closest matches, which each miss one word.
    let isClosestMatch: Bool
    /// Matches outside the selected filters, counted only when the
    /// filters hide every match.
    let hiddenMatchCount: Int
    let sections: [Section]
    let isSearching: Bool
    let unit: WeightUnit

    private let lastInstanceLookup: [String: LastExerciseInstance]

    init(
        items: [ExerciseCatalogItem],
        query: String,
        filter: ExerciseCatalogFilter,
        lastInstanceLookup: [String: LastExerciseInstance],
        unit: WeightUnit,
        includes: (ExerciseCatalogItem) -> Bool = { _ in true }
    ) {
        // Rows and detail selection share the same UUID, so both must resolve
        // to the first eligible occurrence before grouping or ranking.
        var seenIDs = Set<UUID>()
        let eligibleItems = items.filter { includes($0) && seenIDs.insert($0.id).inserted }
        let isSearching = !query.trimmingCharacters(in: .whitespaces).isEmpty

        self.eligibleItems = eligibleItems
        self.isSearching = isSearching
        self.lastInstanceLookup = lastInstanceLookup
        self.unit = unit

        if isSearching {
            // Index every eligible item, not only the filtered ones, so a
            // typo is corrected against the whole catalog and hidden
            // matches can be counted.
            let index = ExerciseSearchIndex(items: eligibleItems)
            let plan = index.plan(for: query)
            let results = index.rank(
                plan,
                trackedKeys: Set(lastInstanceLookup.keys),
                where: filter.matches
            )
            searchResults = results
            searchCorrection = results.isEmpty ? nil : plan.correctedQuery
            isClosestMatch = !results.isEmpty && plan.isClosestMatch
            hiddenMatchCount = results.isEmpty && !filter.isEmpty ? index.rank(plan).count : 0
            sections = []
        } else {
            searchResults = []
            searchCorrection = nil
            isClosestMatch = false
            hiddenMatchCount = 0
            sections = eligibleItems.filter(filter.matches).groupedByMuscle.map {
                Section(group: $0.group, items: $0.items)
            }
        }
    }

    /// The line above search results that names a correction or says the
    /// results are only close. Nil when the results need no explanation.
    var searchNote: String? {
        switch (searchCorrection, isClosestMatch) {
        case let (correction?, true): "Closest results for \"\(correction)\""
        case (nil, true): "No exact matches. Showing closest results."
        case let (correction?, false): "Results for \"\(correction)\""
        case (nil, false): nil
        }
    }

    var hasEligibleItems: Bool {
        !eligibleItems.isEmpty
    }

    func lastInstance(for item: ExerciseCatalogItem) -> LastExerciseInstance? {
        lastInstanceLookup[item.historyKey]
    }

    /// Chips for each facet that lead to at least one exercise given the
    /// other facets' choices. A facet's own choice is ignored so its
    /// siblings stay visible as alternatives, and a selected chip is
    /// always kept so it can be turned off. Facets with no chips drop out.
    func filterGroups(for filter: ExerciseCatalogFilter) -> [ExerciseCatalogFilterGroup] {
        ExerciseCatalogFacet.allCases.compactMap { facet in
            let candidates = eligibleItems.filter { filter.matches($0, ignoring: facet) }
            let options = facet.options.filter { option in
                filter.isSelected(option) || candidates.contains(where: option.matches)
            }
            return options.isEmpty ? nil : ExerciseCatalogFilterGroup(facet: facet, options: options)
        }
    }

    var hasFavorites: Bool {
        eligibleItems.contains(where: \.isFavorite)
    }

    /// Shared row vocabulary: equipment followed by movement or isolation role.
    func metadataLine(for item: ExerciseCatalogItem) -> String {
        var parts: [String] = [item.equipment.displayName]
        if item.mechanic == .compound, let movementLabel = item.movementLabel {
            parts.append(movementLabel)
        } else if item.mechanic == .isolation {
            if let trainingRole = item.trainingRole {
                parts.append(trainingRole.displayName)
            }
            parts.append("Isolation")
        }
        return parts.joined(separator: " · ")
    }
}

/// Persisted actions exposed to both catalog-row renderers.
struct ExerciseCatalogBrowserActions {
    let allowsEditing: Bool

    private let onToggleFavorite: (ExerciseCatalogItem) -> Void
    private let onEdit: (ExerciseCatalogItem) -> Void
    private let onDuplicate: (ExerciseCatalogItem) -> Void
    private let onRequestDelete: (ExerciseCatalogItem) -> Void

    init(
        allowsEditing: Bool,
        onToggleFavorite: @escaping (ExerciseCatalogItem) -> Void,
        onEdit: @escaping (ExerciseCatalogItem) -> Void,
        onDuplicate: @escaping (ExerciseCatalogItem) -> Void,
        onRequestDelete: @escaping (ExerciseCatalogItem) -> Void
    ) {
        self.allowsEditing = allowsEditing
        self.onToggleFavorite = onToggleFavorite
        self.onEdit = onEdit
        self.onDuplicate = onDuplicate
        self.onRequestDelete = onRequestDelete
    }

    func toggleFavorite(_ item: ExerciseCatalogItem) {
        onToggleFavorite(item)
    }

    func edit(_ item: ExerciseCatalogItem) {
        onEdit(item)
    }

    func duplicate(_ item: ExerciseCatalogItem) {
        onDuplicate(item)
    }

    func requestDelete(_ item: ExerciseCatalogItem) {
        onRequestDelete(item)
    }
}

/// Ownership-aware action copy shared by Library rows and Exercise Detail.
/// Bundled records remain configurable and hideable without implying that the
/// user can rewrite or permanently delete the app's canonical exercise.
enum ExerciseCatalogActionCopy {
    static func editTitle(for item: ExerciseCatalogItem) -> String {
        item.isUserCreated ? "Edit" : "Exercise defaults"
    }

    static func removalTitle(for item: ExerciseCatalogItem) -> String {
        item.isUserCreated ? "Delete" : "Hide from library"
    }

    static func removalConfirmationTitle(for item: ExerciseCatalogItem) -> String {
        item.isUserCreated
            ? "Delete \"\(item.name)\"?"
            : "Hide \"\(item.name)\"?"
    }

    static func removalConfirmationAction(for item: ExerciseCatalogItem) -> String {
        item.isUserCreated ? "Delete" : "Hide"
    }

    static func removalMessage(for item: ExerciseCatalogItem) -> String {
        if item.isUserCreated {
            return "Removes the exercise from your catalog. Templates and history that already reference it stay intact."
        }
        return "Hides the exercise from your catalog. To bring it back, reset the exercise catalog in Settings, which also removes your custom exercises and edits. Templates and history that already reference it stay intact."
    }
}

/// Query and mutation host. Its content closure keeps surface rendering local.
struct ExerciseCatalogBrowserHost<Content: View>: View {
    let query: String
    let filter: ExerciseCatalogFilter
    let includes: (ExerciseCatalogItem) -> Bool
    let allowsCatalogEditing: Bool
    let onEdit: (ExerciseCatalogItem) -> Void
    let onDuplicate: (ExerciseCatalogItem) -> Void
    let content: (ExerciseCatalogBrowserSnapshot, ExerciseCatalogBrowserActions) -> Content

    @Environment(\.modelContext) private var modelContext
    @Environment(\.sessionAnalytics) private var sessionAnalytics

    @Query private var items: [ExerciseCatalogItem]

    @AppStorage(SettingsKey.weightUnit)
    private var unitRaw: String = SettingsDefaults.weightUnit

    @State private var pendingDeleteItem: ExerciseCatalogItem?
    @State private var saveError: SaveErrorBox?

    init(
        query: String,
        filter: ExerciseCatalogFilter,
        includes: @escaping (ExerciseCatalogItem) -> Bool = { _ in true },
        allowsCatalogEditing: Bool = true,
        onEdit: @escaping (ExerciseCatalogItem) -> Void,
        onDuplicate: @escaping (ExerciseCatalogItem) -> Void,
        @ViewBuilder content: @escaping (
            ExerciseCatalogBrowserSnapshot,
            ExerciseCatalogBrowserActions
        ) -> Content
    ) {
        self.query = query
        self.filter = filter
        self.includes = includes
        self.allowsCatalogEditing = allowsCatalogEditing
        self.onEdit = onEdit
        self.onDuplicate = onDuplicate
        self.content = content
    }

    var body: some View {
        let lookup = sessionAnalytics?.lastInstances ?? [:]
        let snapshot = ExerciseCatalogBrowserSnapshot(
            items: items,
            query: query,
            filter: filter,
            lastInstanceLookup: lookup,
            unit: WeightUnit(rawValue: unitRaw) ?? .lb,
            includes: includes
        )
        let actions = ExerciseCatalogBrowserActions(
            allowsEditing: allowsCatalogEditing,
            onToggleFavorite: toggleFavorite,
            onEdit: onEdit,
            onDuplicate: onDuplicate,
            onRequestDelete: { pendingDeleteItem = $0 }
        )

        content(snapshot, actions)
            .alert(
                pendingDeleteItem.map(ExerciseCatalogActionCopy.removalConfirmationTitle)
                    ?? "Remove exercise?",
                isPresented: Binding(
                    get: { pendingDeleteItem != nil },
                    set: {
                        if !$0 {
                            pendingDeleteItem = nil
                        }
                    }
                )
            ) {
                Button(
                    pendingDeleteItem.map(ExerciseCatalogActionCopy.removalConfirmationAction)
                        ?? "Remove",
                    role: .destructive
                ) {
                    if let item = pendingDeleteItem {
                        delete(item)
                    }
                    pendingDeleteItem = nil
                }
                Button("Cancel", role: .cancel) {
                    pendingDeleteItem = nil
                }
            } message: {
                Text(
                    pendingDeleteItem.map(ExerciseCatalogActionCopy.removalMessage)
                        ?? "Removes the exercise from your catalog."
                )
            }
            .saveErrorAlert($saveError)
    }

    private func toggleFavorite(_ item: ExerciseCatalogItem) {
        do {
            try CatalogMutationBoundary(context: modelContext).toggleFavorite(item)
        } catch {
            saveError = SaveErrorBox(error, situation: .exercise)
            return
        }
        Haptics.tick()
    }

    private func delete(_ item: ExerciseCatalogItem) {
        do {
            try CatalogMutationBoundary(context: modelContext).delete(item)
        } catch {
            saveError = SaveErrorBox(error, situation: .deletion)
            return
        }
        Haptics.soft()
    }
}

/// Shared chip semantics with surface-owned strip padding and placement.
/// Clear (only while something is selected) and the Favorites toggle lead,
/// then one hairline-separated run of chips per facet.
struct ExerciseCatalogFilterStrip: View {
    let groups: [ExerciseCatalogFilterGroup]
    @Binding var selection: ExerciseCatalogFilter
    let accessibilityPrefix: String
    let spacing: CGFloat
    let horizontalContentPadding: CGFloat

    /// The chip tapped last, scrolled back into view after the tap because
    /// the Clear chip appearing at the front pushes every chip to the right.
    @State private var lastTappedChip: String?

    var body: some View {
        ScrollViewReader { proxy in
            strip
                .onChange(of: selection) {
                    guard let lastTappedChip else { return }
                    withAnimation(.snappy(duration: 0.2)) {
                        proxy.scrollTo(lastTappedChip)
                    }
                }
        }
    }

    private var strip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            GlassEffectContainer(spacing: spacing) {
                HStack(spacing: spacing) {
                    if !selection.isEmpty {
                        clearChip
                    }
                    chip(
                        title: "Favorites",
                        systemImage: selection.favoritesOnly ? "star.fill" : "star",
                        identifierSuffix: "Favorites",
                        isSelected: selection.favoritesOnly
                    ) {
                        selection.favoritesOnly.toggle()
                    }
                    ForEach(groups, id: \.facet) { group in
                        groupDivider
                        HStack(spacing: spacing) {
                            ForEach(group.options, id: \.self) { option in
                                chip(
                                    title: option.displayName,
                                    identifierSuffix: option.accessibilitySuffix,
                                    isSelected: selection.isSelected(option)
                                ) {
                                    selection.toggle(option)
                                }
                            }
                        }
                        .accessibilityElement(children: .contain)
                        .accessibilityLabel(group.facet.title)
                    }
                }
                .animation(.snappy(duration: 0.2), value: selection)
            }
            .padding(.horizontal, horizontalContentPadding)
        }
        .scrollClipDisabled()
    }

    private var clearChip: some View {
        Button {
            Haptics.selection()
            lastTappedChip = "Favorites"
            selection = .all
        } label: {
            Label("Clear", systemImage: "xmark")
                .labelStyle(.titleAndIcon)
                .font(Typography.sectionLabel)
                .foregroundStyle(Ink.primary)
                .padding(.horizontal, Space.lg)
                .frame(minHeight: Space.tapMin)
                .coloredGlassControl(cornerRadius: Radius.pill, fill: nil)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Clear filters")
        .accessibilityIdentifier("\(accessibilityPrefix)Clear")
        .transition(.opacity.combined(with: .scale(scale: 0.9)))
    }

    private var groupDivider: some View {
        Rectangle()
            .fill(Ink.quaternary)
            .frame(width: 1, height: Space.lg + Space.sm)
            .padding(.horizontal, Space.xs)
            .accessibilityHidden(true)
    }

    private func chip(
        title: String,
        systemImage: String? = nil,
        identifierSuffix: String,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            Haptics.selection()
            lastTappedChip = identifierSuffix
            action()
        } label: {
            HStack(spacing: Space.xs) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .accessibilityHidden(true)
                }
                Text(title)
            }
            .font(Typography.sectionLabel)
            .foregroundStyle(isSelected ? Tint.onAccent : Ink.secondary)
            .padding(.horizontal, Space.lg)
            .frame(minHeight: Space.tapMin)
            .coloredGlassControl(
                cornerRadius: Radius.pill,
                fill: isSelected ? Tint.inProgress : nil
            )
        }
        .buttonStyle(.plain)
        .id(identifierSuffix)
        .accessibilityLabel(title)
        .accessibilityIdentifier("\(accessibilityPrefix)\(identifierSuffix)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityValue(isSelected ? "Selected" : "Not selected")
    }
}

private struct ExerciseCatalogActionMenu: View {
    let item: ExerciseCatalogItem
    let actions: ExerciseCatalogBrowserActions

    var body: some View {
        Button {
            actions.toggleFavorite(item)
        } label: {
            Label(
                item.isFavorite ? "Unfavorite" : "Favorite",
                systemImage: item.isFavorite ? "star.slash" : "star"
            )
        }

        Button {
            actions.edit(item)
        } label: {
            Label(
                ExerciseCatalogActionCopy.editTitle(for: item),
                systemImage: "pencil"
            )
        }

        if item.catalogID != nil, !item.isUserCreated {
            Button {
                actions.duplicate(item)
            } label: {
                Label("Duplicate as Custom", systemImage: "plus.square.on.square")
            }
        }

        Button(role: .destructive) {
            actions.requestDelete(item)
        } label: {
            Label(
                ExerciseCatalogActionCopy.removalTitle(for: item),
                systemImage: item.isUserCreated ? "trash" : "eye.slash"
            )
        }
    }
}

extension View {
    @ViewBuilder
    func exerciseCatalogActions(
        for item: ExerciseCatalogItem,
        actions: ExerciseCatalogBrowserActions
    ) -> some View {
        if actions.allowsEditing {
            contextMenu {
                ExerciseCatalogActionMenu(item: item, actions: actions)
            }
        } else {
            self
        }
    }
}
