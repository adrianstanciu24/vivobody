//
//  LibraryExercisesContent.swift
//  vivobody
//
//  One pinned search surface for grouped browsing and ranked exercise results.
//

import SwiftUI
import VivoKit

struct LibraryExercisesContent: View {
    enum Presentation {
        case library(BrowserNavigation<UUID>)
        case workout(allowsComparison: Bool, onPick: (ExerciseCatalogItem) -> Void)
    }

    let browser: ExerciseCatalogBrowserSnapshot
    let listing: LibraryListing
    let actions: ExerciseCatalogBrowserActions
    let presentation: Presentation
    @Binding var searchText: String
    @Binding var customExerciseTarget: CatalogEditorTarget?
    @Binding var exerciseFilter: ExerciseCatalogFilter

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.sessionAnalytics) private var analytics
    @FocusState private var searching: Bool
    @State private var showsFilters = false
    @State private var position = ScrollPosition(edge: .top)
    @State private var pastMap = false
    @State private var allowUnrankedRows = false

    private var searchActive: Bool {
        searching || !searchText.isEmpty
    }

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 0, pinnedViews: [.sectionHeaders]) {
                if case let .library(navigation) = presentation, !searchActive {
                    let beside = navigation.showsDetailBeside
                    LibraryAnatomy(listing: listing, filter: $exerciseFilter)
                        .aspectRatio(beside ? 1.6 : dynamicTypeSize.isAccessibilitySize ? 1.45 : 1, contentMode: .fit)
                        .frame(maxHeight: beside ? nil : 420)
                        .onScrollVisibilityChange(threshold: 0.01) { visible in
                            pastMap = !visible
                        }
                    if exerciseFilter.selections[.bodyPart] == nil {
                        Group {
                            if analytics?.hasCoreReports == false {
                                InstrumentLoading(label: "Reading history")
                            } else {
                                Text("Tap a muscle to filter")
                                    .instrumentCaption()
                                    .accessibilityHidden(true)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, Space.gutter)
                        .padding(.vertical, Space.xs)
                    }
                }
                Section {
                    results
                        .padding(.horizontal, Space.gutter)
                } header: {
                    controls
                }
            }
            .padding(.bottom, Space.xxl)
        }
        .scrollPosition($position)
        .scrollDismissesKeyboard(.interactively)
        .scrollEdgeEffectStyle(.soft, for: .bottom)
        .background(Surface.instrument.ignoresSafeArea())
        .onChange(of: searching) {
            if searching {
                position.scrollTo(edge: .top)
            }
        }
        .onChange(of: searchText) { position.scrollTo(edge: .top) }
        .onChange(of: exerciseFilter) {
            if case .library = presentation, !searchActive, !pastMap {
                return
            }
            position.scrollTo(edge: .top)
        }
        .sheet(isPresented: $showsFilters) {
            LibraryFilters(browser: browser, filter: $exerciseFilter, count: listing.ids.count)
        }
    }

    private var controls: some View {
        HStack(spacing: Space.sm) {
            searchField
            if searchActive {
                Button {
                    searching = false
                    searchText = ""
                    position.scrollTo(edge: .top)
                } label: {
                    Image(systemName: "xmark")
                        .frame(width: Space.tapMin, height: Space.tapMin)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Close")
            } else {
                Button { customExerciseTarget = .create } label: {
                    Image(systemName: "plus")
                        .frame(width: Space.tapMin, height: Space.tapMin)
                        .background(Surface.cardTintBright, in: Circle())
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Create custom exercise")
            }
        }
        .font(.body.weight(.medium))
        .buttonStyle(.plain)
        .padding(.horizontal, Space.gutter)
        .padding(.vertical, Space.sm)
        .background {
            Surface.instrument.padding(.top, pastMap || searchActive ? -140 : 0)
        }
    }

    private var searchField: some View {
        HStack(spacing: 0) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(Ink.secondary)
                .accessibilityHidden(true)
                .padding(.trailing, Space.sm)
            TextField("Search exercises", text: $searchText)
                .font(.body)
                .focused($searching)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.search)
                .frame(minHeight: Space.tapMin)
                .contentShape(Rectangle())
                .onTapGesture { searching = true }
            if !searchText.isEmpty {
                Button {
                    searchText = ""
                    searching = true
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(Ink.secondary)
                        .frame(width: Space.tapMin, height: Space.tapMin)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Clear text")
            }
            Rectangle().fill(Surface.edgeBright).frame(width: 1, height: 20)
            Button { showsFilters = true } label: {
                Image(systemName: exerciseFilter.isEmpty ? "slider.horizontal.3" : "line.3.horizontal.decrease.circle.fill")
                    .foregroundStyle(exerciseFilter.isEmpty ? Ink.training : Tint.primaryText)
                    .frame(width: Space.tapMin + Space.sm, height: Space.tapMin)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Filters")
            .accessibilityValue(exerciseFilter.summary)
            .accessibilityIdentifier("libraryFilters")
        }
        .padding(.leading, Space.lg)
        .background(Surface.cardTintBright, in: Capsule())
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }

    @ViewBuilder
    private var results: some View {
        if listing.sections.isEmpty {
            if browser.hiddenMatchCount > 0 {
                ExerciseSearchHiddenMatchesState(
                    filter: exerciseFilter,
                    matchCount: browser.hiddenMatchCount,
                    onClearFilters: { exerciseFilter = .all }
                )
                .padding(.top, Space.lg)
            } else {
                emptyState
            }
        } else {
            if !exerciseFilter.isEmpty {
                Text(exerciseFilter.summary)
                    .instrumentCaption()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, Space.sm)
            }
            if let note = browser.searchNote {
                ExerciseSearchNote(text: note)
                    .padding(.top, Space.sm)
            }
            if !searchActive, !allowUnrankedRows, analytics?.hasCoreReports == false, let first = listing.sections.first {
                sectionHeading(first)
                PendingTrainingRows()
                    .task {
                        // Don't swap tap targets during initial ranking, but a stalled
                        // history read must never keep the catalog out of reach.
                        try? await Task.sleep(for: .seconds(1))
                        guard !Task.isCancelled else { return }
                        allowUnrankedRows = true
                    }
            } else {
                ForEach(listing.sections) { section in
                    sectionHeading(section)
                    if section.personalCount > 0, section.personalCount < section.items.count {
                        groupHeading("Your exercises")
                        ForEach(section.items.prefix(section.personalCount)) { item in
                            row(item)
                        }
                        groupHeading("Explore")
                        ForEach(section.items.dropFirst(section.personalCount)) { item in
                            row(item)
                        }
                    } else {
                        ForEach(section.items) { item in
                            row(item)
                        }
                    }
                }
            }
        }
    }

    private func groupHeading(_ title: String) -> some View {
        HStack(spacing: Space.md) {
            Text(title)
                .instrumentCaption()
                .accessibilityAddTraits(.isHeader)
            Rectangle().fill(Surface.edgeBright).frame(height: 1)
        }
        .padding(.top, Space.lg)
        .padding(.bottom, Space.xs)
    }

    private func sectionHeading(_ section: LibraryListing.Section) -> some View {
        let tracked = section.items.count { browser.lastInstance(for: $0) != nil }
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Space.xs))
            : AnyLayout(HStackLayout(alignment: .top, spacing: Space.sm))
        return layout {
            Text(section.title.uppercased())
                .font(.system(.largeTitle, design: .rounded, weight: .bold))
                .tracking(-1.5)
                .foregroundStyle(Ink.studio)
                .accessibilityLabel(section.title)
                .accessibilityAddTraits(.isHeader)
            let count = section.items.count
            let description = count == 1 ? "1 exercise" : "\(count) exercises"
            Text(dynamicTypeSize.isAccessibilitySize ? description : count.formatted())
                .font(.system(.headline, design: .rounded, weight: .bold))
                .foregroundStyle(Tint.primaryText)
                .fixedSize(horizontal: !dynamicTypeSize.isAccessibilitySize, vertical: true)
                .padding(.top, Space.xs)
                .accessibilityLabel(description)
            if tracked > 0 {
                if !dynamicTypeSize.isAccessibilitySize {
                    Spacer(minLength: 0)
                }
                Text("\(tracked) tracked")
                    .instrumentCaption()
                    .padding(.top, Space.sm)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, Space.xxl)
        .overlay(alignment: .top) {
            if analytics?.hasCoreReports == false, section.id == listing.sections.first?.id,
               searchActive || exerciseFilter.selections[.bodyPart] != nil || isPicker
            {
                InstrumentLoading(label: "Reading history")
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            }
        }
        .padding(.bottom, Space.sm)
    }

    private var isPicker: Bool {
        if case .workout = presentation {
            return true
        }
        return false
    }

    private func row(_ item: ExerciseCatalogItem) -> some View {
        let label = exerciseRow(item: item, last: browser.lastInstance(for: item))
        return Group {
            switch presentation {
            case let .library(navigation):
                Button { navigation.open(item.id) } label: { label }
                    .browserRowSelection(navigation.isHighlighted(item.id))
            case let .workout(allowsComparison, onPick):
                NavigationLink {
                    ExerciseDetailScreen(item: item, allowsComparison: allowsComparison, onPickAndDismiss: onPick)
                } label: { label }
            }
        }
        .buttonStyle(.plain)
        .exerciseCatalogActions(for: item, actions: actions)
    }

    private func exerciseRow(item: ExerciseCatalogItem, last: LastExerciseInstance?) -> some View {
        let stacked = dynamicTypeSize >= .xxLarge
        let layout = stacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Space.sm))
            : AnyLayout(HStackLayout(alignment: .center, spacing: Space.lg))
        return layout {
            if !stacked {
                LibraryThumbnail(item: item)
            }
            VStack(alignment: .leading, spacing: Space.xs) {
                HStack(alignment: .firstTextBaseline, spacing: Space.xs) {
                    Text(item.name)
                        .font(.system(.title3, design: .rounded, weight: .semibold))
                        .tracking(-0.5)
                        .foregroundStyle(Ink.training)
                        .fixedSize(horizontal: false, vertical: true)
                    if item.isFavorite {
                        Image(systemName: "star.fill")
                            .font(Typography.caption)
                            .foregroundStyle(Tint.primaryText)
                            .accessibilityLabel("Favorite")
                    }
                }
                Text(metadata(for: item))
                    .accessibilityLabel(spokenMetadata(for: item))
                    .font(Typography.sectionLabel)
                    .foregroundStyle(Ink.secondary)
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 2)
            }

            if let last {
                if !stacked {
                    Spacer(minLength: 0)
                }
                VStack(alignment: stacked ? .leading : .trailing, spacing: Space.xs) {
                    Text(last.metricLabel(unit: browser.unit))
                        .font(Typography.metricInline)
                        .foregroundStyle(last.isAllTimeBest ? Tint.primaryText : Ink.primary)
                        .monospacedDigit()
                    Text(RelativeDate.short(last.sessionDate))
                        .font(Typography.caption)
                        .foregroundStyle(Ink.secondary)
                }
                .layoutPriority(1)
            }
        }
        .frame(maxWidth: .infinity, minHeight: Space.rowMin, alignment: .leading)
        .padding(.vertical, Space.md)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private func spokenMetadata(for item: ExerciseCatalogItem) -> String {
        if case .workout = presentation, exerciseFilter.muscle == nil {
            return browser.metadataLine(for: item)
        }
        return metadata(for: item)
    }

    private func metadata(for item: ExerciseCatalogItem) -> String {
        let equipment = item.equipment.displayName
        guard browser.isSearching, let muscle = exerciseFilter.muscle, let role = item.role(for: muscle) else { return equipment }
        return "\(role.displayName) · \(equipment)"
    }

    /// The Favorites scope gets a teaching empty state (title +
    /// smaller description, no CTA) — creating a new exercise
    /// wouldn't fill it; starring an existing one would.
    @ViewBuilder
    private var emptyState: some View {
        if searchText.trimmingCharacters(in: .whitespaces).isEmpty,
           exerciseFilter.favoritesOnly,
           !browser.hasFavorites
        {
            ContentUnavailableView {
                Label("No favorite exercises yet", systemImage: "dumbbell")
            } description: {
                Text("Long-press an exercise to favorite it.")
            }
        } else if !exerciseFilter.isEmpty {
            ContentUnavailableView {
                Label(emptyMessage, systemImage: "dumbbell")
            } actions: {
                Button {
                    Haptics.selection()
                    exerciseFilter = .all
                } label: {
                    Text("Clear filters")
                }
                .primaryButtonStyle()
            }
        } else {
            ContentUnavailableView {
                Label(emptyMessage, systemImage: "dumbbell")
            } actions: {
                Button {
                    customExerciseTarget = .create
                } label: {
                    Text("Create custom exercise")
                }
                .primaryButtonStyle()
            }
        }
    }

    private var emptyMessage: String {
        let trimmed = searchText.trimmingCharacters(in: .whitespaces)
        if !trimmed.isEmpty {
            return "No exercises match \"\(trimmed)\"."
        }
        return exerciseFilter.isEmpty
            ? "Your catalog is empty."
            : "No exercises in \(exerciseFilter.summary)."
    }
}
