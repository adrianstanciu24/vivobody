//
//  LibraryFilters.swift
//  vivobody
//
//  The filter sheet shares its target selection with the anatomical model.
//

import SwiftUI
import VivoKit

struct LibraryFilters: View {
    let browser: ExerciseCatalogBrowserSnapshot
    @Binding var filter: ExerciseCatalogFilter
    let count: Int
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Toggle("Favorites only", isOn: $filter.favoritesOnly)
                Section("Target") {
                    facetPicker(.bodyPart, options: MuscleGroup.allCases.map { .bodyPart($0) })
                    Picker("Muscle", selection: binding(for: .bodyPart, muscleOnly: true)) {
                        Text("Any").tag(nil as ExerciseCatalogFilterOption?)
                        ForEach(MuscleGroup.allCases, id: \.self) { group in
                            Section(group.displayName) {
                                ForEach(Muscle.allCases.filter { $0.group == group }, id: \.self) { muscle in
                                    Text(muscle.displayName).tag(ExerciseCatalogFilterOption.muscle(muscle))
                                }
                            }
                        }
                    }
                    .pickerStyle(.navigationLink)
                }
                Section("Exercise") {
                    ForEach(browser.filterGroups(for: filter).filter { $0.facet != .bodyPart }, id: \.facet) { group in
                        facetPicker(group.facet, options: group.options)
                    }
                }
            }
            .navigationTitle("Filters")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Reset") { filter = .all }.disabled(filter.isEmpty)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .safeAreaBar(edge: .bottom, spacing: 0) {
                Button("Show \(CountLabel.string(count, "exercise"))") { dismiss() }
                    .primaryButtonStyle()
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, Space.sm)
                    .background(Surface.background.ignoresSafeArea(edges: .bottom))
            }
        }
    }

    private func facetPicker(_ facet: ExerciseCatalogFacet, options: [ExerciseCatalogFilterOption]) -> some View {
        Picker(facet.title, selection: binding(for: facet)) {
            Text("Any").tag(nil as ExerciseCatalogFilterOption?)
            ForEach(options, id: \.self) { option in
                Text(option.displayName).tag(option)
            }
        }
        .frame(minHeight: Space.tapMin)
    }

    private func binding(for facet: ExerciseCatalogFacet, muscleOnly: Bool = false) -> Binding<ExerciseCatalogFilterOption?> {
        Binding {
            if facet == .bodyPart, (filter.muscle != nil) != muscleOnly {
                return nil
            }
            return filter.selections[facet]
        } set: { selection in
            if let selection {
                if !filter.isSelected(selection) {
                    filter.toggle(selection)
                }
            } else if let active = filter.selections[facet] {
                filter.toggle(active)
            }
        }
    }
}
