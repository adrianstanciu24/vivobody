//
//  LibraryListing.swift
//  vivobody
//
//  Map highlights, visible sections and split selection use the same result set.
//

import Foundation

struct LibraryListing {
    struct Section: Identifiable {
        let title: String
        let items: [ExerciseCatalogItem]
        var id: String {
            title
        }
    }

    let sections: [Section]
    let ids: [UUID]
    let channels: [String: MuscleMapChannels]

    init(browser: ExerciseCatalogBrowserSnapshot, filter: ExerciseCatalogFilter) {
        let items = browser.isSearching ? browser.searchResults : browser.sections.flatMap(\.items)
        if browser.isSearching {
            sections = items.isEmpty ? [] : [Section(title: "Results", items: items)]
        } else if let muscle = filter.muscle {
            let byRole = Dictionary(grouping: items) { $0.role(for: muscle) }
            sections = MuscleRole.allCases.compactMap { role in
                guard let matches = byRole[role] else { return nil }
                return Section(title: role.displayName, items: matches)
            }
        } else {
            sections = browser.sections.map { Section(title: $0.group.displayName, items: $0.items) }
        }
        ids = sections.flatMap { $0.items.map(\.id) }

        // Light the actual targets of the remaining catalog, never workout history.
        var targets: Set<Muscle> = []
        if let muscle = filter.muscle {
            targets.insert(muscle)
        } else if !browser.isSearching {
            for item in items {
                for (key, value) in item.muscleInvolvementSnapshot where MuscleRole(snapshotValue: value) == .primary {
                    if let muscle = Muscle(rawValue: key) {
                        targets.insert(muscle)
                    }
                }
            }
        }
        let heat = MuscleMapChannels(intensity: filter.muscle == nil ? 0.55 : 1)
        channels = Dictionary(targets.flatMap(\.nodeNames).map { ($0, heat) }, uniquingKeysWith: { first, _ in first })
    }
}

extension ExerciseCatalogItem {
    func role(for muscle: Muscle) -> MuscleRole? {
        muscleInvolvementSnapshot[muscle.rawValue].flatMap(MuscleRole.init(snapshotValue:))
    }
}
