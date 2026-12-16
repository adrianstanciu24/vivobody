//
//  LibraryExercisesContent.swift
//  vivobody
//
//  One pinned search surface for grouped browsing and ranked exercise results.
//

import SwiftUI
import VivoKit

struct LibraryExercisesContent: View {
    let browser: ExerciseCatalogBrowserSnapshot
    let listing: LibraryListing
    let actions: ExerciseCatalogBrowserActions
    let navigation: BrowserNavigation<UUID>
    @Binding var searchText: String
    @Binding var customExerciseTarget: CatalogEditorTarget?
    @Binding var exerciseFilter: ExerciseCatalogFilter

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @FocusState private var searching: Bool
    @State private var showsFilters = false
    @State private var position = ScrollPosition(edge: .top)
    @State private var pastMap = false

    private var searchActive: Bool {
        searching || !searchText.isEmpty
    }

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 0, pinnedViews: [.sectionHeaders]) {
                if !searchActive {
                    LibraryAnatomy(listing: listing, filter: $exerciseFilter)
                        .aspectRatio(dynamicTypeSize.isAccessibilitySize ? 1.45 : 1, contentMode: .fit)
                        .frame(maxHeight: navigation.showsDetailBeside ? 265 : 420)
                        .onScrollVisibilityChange(threshold: 0.01) { visible in
                            pastMap = !visible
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
            if searchActive || pastMap {
                position.scrollTo(edge: .top)
            }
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
            ForEach(listing.sections) { section in
                sectionHeading(section)
                ForEach(section.items) { item in
                    row(item, browser: browser, actions: actions)
                        .overlay(alignment: .bottom) { Divider() }
                }
            }
        }
    }

    private func sectionHeading(_ section: LibraryListing.Section) -> some View {
        let tracked = section.items.count { browser.lastInstance(for: $0) != nil }
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Space.xs))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: Space.sm))
        return layout {
            Text(section.title)
                .font(.system(.title, design: .rounded, weight: .semibold))
                .tracking(-0.8)
                .foregroundStyle(Ink.training)
                .accessibilityAddTraits(.isHeader)
            if !dynamicTypeSize.isAccessibilitySize {
                Spacer(minLength: 0)
            }
            Text(sectionSubtitle(total: section.items.count, tracked: tracked))
                .instrumentCaption()
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, Space.lg)
        .padding(.bottom, Space.xs)
    }

    private func sectionSubtitle(total: Int, tracked: Int) -> String {
        let exercises = total == 1 ? "1 exercise" : "\(total) exercises"
        guard tracked > 0 else { return exercises }
        return "\(exercises) · \(tracked) tracked"
    }

    /// Row classifier: an exercise lifted within the last 14 days
    /// reads prominent (brighter name, larger weight×reps numeral);
    /// everything else stays tighter. Mirrors the History list's
    /// elevated-recent / quiet-older split, keyed on the exercise's
    /// last-performed date.
    private func row(
        _ item: ExerciseCatalogItem,
        browser: ExerciseCatalogBrowserSnapshot,
        actions: ExerciseCatalogBrowserActions
    ) -> some View {
        let last = browser.lastInstance(for: item)
        let isRecent: Bool = {
            guard let last else { return false }
            let days = Calendar.current.dateComponents(
                [.day],
                from: Calendar.current.startOfDay(for: last.sessionDate),
                to: Calendar.current.startOfDay(for: Date())
            ).day ?? .max
            return days <= 14
        }()

        return rowButton(item: item, actions: actions) {
            exerciseRow(
                item: item,
                last: last,
                prominent: last != nil && isRecent,
                browser: browser
            )
        }
    }

    /// Extracted so both row tiers share one navigation site + one
    /// context menu.
    private func rowButton(
        item: ExerciseCatalogItem,
        actions: ExerciseCatalogBrowserActions,
        @ViewBuilder label: () -> some View
    ) -> some View {
        let id = item.id
        return Button {
            navigation.open(id)
        } label: {
            label()
        }
        .buttonStyle(.plain)
        .browserRowSelection(navigation.isHighlighted(id))
        .exerciseCatalogActions(for: item, actions: actions)
    }

    // MARK: Exercise row

    private func exerciseRow(
        item: ExerciseCatalogItem,
        last: LastExerciseInstance?,
        prominent: Bool,
        browser: ExerciseCatalogBrowserSnapshot
    ) -> some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Space.sm))
            : AnyLayout(HStackLayout(alignment: .center, spacing: Space.md))
        return layout {
            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline, spacing: Space.xs) {
                    Text(item.name)
                        .font(Typography.sectionHeading)
                        .foregroundStyle(Ink.training)
                        .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 2)
                        .fixedSize(horizontal: false, vertical: true)
                    if item.isFavorite {
                        Image(systemName: "star.fill")
                            .font(Typography.caption)
                            .foregroundStyle(Tint.primaryText)
                            .accessibilityLabel("Favorite")
                    }
                }
                Text(metadata(for: item))
                    .font(Typography.caption)
                    .foregroundStyle(Ink.secondary)
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 2)
            }

            if !dynamicTypeSize.isAccessibilitySize {
                Spacer(minLength: Space.sm)
            }

            rowTrailing(last: last, prominent: prominent, unit: browser.unit)

            if !navigation.showsDetailBeside, !dynamicTypeSize.isAccessibilitySize {
                Image(systemName: "chevron.right")
                    .font(Typography.caption)
                    .foregroundStyle(Ink.quaternary)
                    .accessibilityHidden(true)
            }
        }
        .frame(minHeight: prominent ? Space.rowMin : Space.tapMin, alignment: .leading)
        .padding(.vertical, Space.sm)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    /// Trailing side is history-only. Never-logged exercises show
    /// nothing here — catalog defaults are input seeds, not numbers
    /// worth displaying as if they were the user's own.
    @ViewBuilder
    private func rowTrailing(
        last: LastExerciseInstance?,
        prominent: Bool,
        unit: WeightUnit
    ) -> some View {
        if let last {
            // Keep the numeral on one line and let it hold its width:
            // a long name should wrap to two lines rather than squeeze
            // "180 × 10" into a wrapped, oversized stack over the date.
            VStack(alignment: dynamicTypeSize.isAccessibilitySize ? .leading : .trailing, spacing: 2) {
                Text(last.metricLabel(unit: unit))
                    .font(prominent ? Typography.statValueCompact : Typography.metricInline)
                    .foregroundStyle(last.isAllTimeBest ? Tint.primaryText : Ink.primary)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(RelativeDate.short(last.sessionDate))
                    .font(Typography.caption)
                    .foregroundStyle(Ink.quaternary)
            }
            .layoutPriority(1)
        }
    }

    private func metadata(for item: ExerciseCatalogItem) -> String {
        let metadata = browser.metadataLine(for: item)
        guard browser.isSearching, let muscle = exerciseFilter.muscle, let role = item.role(for: muscle) else { return metadata }
        return "\(role.displayName) · \(metadata)"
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
