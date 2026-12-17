//
//  LibraryListing.swift
//  vivobody
//
//  Catalog sections, split selection and anatomy highlights.
//

import Foundation

struct LibraryListing {
    struct Section: Identifiable {
        let title: String
        let items: [ExerciseCatalogItem]
        let personalCount: Int

        init(title: String, items: [ExerciseCatalogItem], personalizeWith browser: ExerciseCatalogBrowserSnapshot? = nil) {
            self.title = title
            guard let browser else {
                self.items = items
                personalCount = 0
                return
            }

            var personal: [(item: ExerciseCatalogItem, date: Date)] = []
            var explore: [ExerciseCatalogItem] = []
            for item in items {
                let last = browser.lastInstance(for: item)
                if item.isFavorite || last != nil {
                    personal.append((item, last?.sessionDate ?? .distantPast))
                } else {
                    explore.append(item)
                }
            }
            personal.sort { $0.date > $1.date }
            personalCount = personal.count
            self.items = personal.map(\.item) + explore
        }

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
                return Section(title: role.displayName, items: matches, personalizeWith: browser)
            }
        } else {
            sections = browser.sections.map { Section(title: $0.group.displayName, items: $0.items, personalizeWith: browser) }
        }
        ids = sections.flatMap { $0.items.map(\.id) }

        let targets: [Muscle]
        switch filter.selections[.bodyPart] {
        case let .muscle(muscle):
            targets = [muscle]
        case let .bodyPart(group):
            targets = Muscle.allCases.filter { $0.group == group }
        default:
            targets = []
        }
        let heat = MuscleMapChannels(intensity: 1)
        channels = Dictionary(targets.flatMap(\.nodeNames).map { ($0, heat) }, uniquingKeysWith: { first, _ in first })
    }
}

extension ExerciseCatalogItem {
    func role(for muscle: Muscle) -> MuscleRole? {
        muscleInvolvementSnapshot[muscle.rawValue].flatMap(MuscleRole.init(snapshotValue:))
    }
}
