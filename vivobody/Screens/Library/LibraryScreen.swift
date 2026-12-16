//
//  LibraryScreen.swift
//  vivobody
//
//  Library owns the exercise browser selection across compact and wide layouts.
//

import SwiftUI

struct LibraryScreen: View {
    @Bindable var appState: AppState

    @Environment(\.appDisplayLayout) private var displayLayout
    @State private var searchText = ""
    @State private var selectedItemID: UUID?
    @State private var exerciseFilter: ExerciseCatalogFilter = .all

    /// Automatic strength-routine planning stays compiled but hidden from the
    /// product UI. DEBUG verification may open it directly so its behavior and
    /// accessibility remain covered while the feature is not publicly exposed.
    @State private var showsStrengthRoutineBuilder = {
        #if DEBUG
            UITestSupport.opensStrengthRoutineBuilder
        #else
            false
        #endif
    }()

    /// Custom-exercise editor sheet target. `.create` for the "+"
    /// button in Library; `.edit(item)` for context
    /// menu Edit on a row.
    @State private var customExerciseTarget: CatalogEditorTarget? = {
        #if DEBUG
            UITestSupport.opensCustomExerciseEditor ? .create : nil
        #else
            nil
        #endif
    }()

    var body: some View {
        ExerciseCatalogBrowserHost(
            query: searchText,
            filter: exerciseFilter,
            onEdit: { customExerciseTarget = .edit($0) },
            onDuplicate: { customExerciseTarget = .duplicate($0) }
        ) { browser, actions in
            let listing = LibraryListing(browser: browser, filter: exerciseFilter)
            BrowserColumns(selection: $selectedItemID) { navigation in
                LibraryExercisesContent(
                    browser: browser,
                    listing: listing,
                    actions: actions,
                    navigation: navigation,
                    searchText: $searchText,
                    customExerciseTarget: $customExerciseTarget,
                    exerciseFilter: $exerciseFilter
                )
                .navigationTitle("Library")
                .toolbar(.hidden, for: .navigationBar)
            } detail: { id, navigation in
                if let item = browser.eligibleItems.first(where: { $0.id == id }) {
                    ExerciseDetailScreen(item: item, onRemoved: navigation.showList, onPickAndDismiss: nil)
                } else {
                    Color.clear.screenBackground()
                }
            }
            .onChange(of: listing.ids, initial: true) { _, ids in
                reconcileSelection(ids)
            }
            .onChange(of: displayLayout.showsBrowserDetail) {
                reconcileSelection(listing.ids)
            }
        }
        .sheet(item: $customExerciseTarget) { target in
            CustomExerciseEditorSheet(target: target)
        }
        .sheet(isPresented: $showsStrengthRoutineBuilder) {
            StrengthRoutineBuilderScreen(appState: appState)
        }
    }

    /// A filter or unfavorite can hide the row behind a pushed detail.
    /// Only the side-by-side browser should replace that selection.
    private func reconcileSelection(_ ids: [UUID]) {
        guard displayLayout.showsBrowserDetail else { return }
        selectedItemID = BrowserSelection.retainOrFirst(selectedItemID, isValid: ids.contains, first: ids.first)
    }
}
