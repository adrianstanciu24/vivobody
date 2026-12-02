//
//  CatalogSyncMerger.swift
//  vivobody
//
//  Collapses bundled catalog rows that iCloud sync duplicated. Every device
//  seeds its own copy of each bundled exercise, so after a sync the store can
//  hold several rows with one catalogID. Every device keeps the same row,
//  otherwise two devices could each delete the other's copy and lose the
//  exercise. Personal fields move to the kept row and workout and template
//  references follow it.
//

import Foundation
import SwiftData

nonisolated enum CatalogSyncMerger {
    struct Outcome {
        /// One row per catalogID, plus any bundled rows without one.
        let survivors: [ExerciseCatalogItem]
        let removedItemIDs: [UUID]
    }

    /// Deletes duplicate rows and rows the user removed on any device.
    /// Changes are left unsaved so the caller commits them in its own
    /// transaction.
    static func collapse(
        _ items: [ExerciseCatalogItem],
        hiddenIDs: Set<String>,
        in context: ModelContext
    ) throws -> Outcome {
        var survivors = items.filter { $0.catalogID == nil }
        var removedItemIDs: [UUID] = []
        var replacements: [UUID: UUID] = [:]

        let groups = Dictionary(grouping: items.filter { $0.catalogID != nil }) {
            $0.catalogID ?? ""
        }
        for (catalogID, rows) in groups {
            if hiddenIDs.contains(catalogID) {
                for row in rows {
                    removedItemIDs.append(row.id)
                    context.delete(row)
                }
                continue
            }
            let ordered = rows.sorted(by: isPreferred)
            let keeper = ordered[0]
            for duplicate in ordered.dropFirst() {
                absorb(duplicate, into: keeper)
                replacements[duplicate.id] = keeper.id
                removedItemIDs.append(duplicate.id)
                context.delete(duplicate)
            }
            survivors.append(keeper)
        }

        if !replacements.isEmpty {
            try repointReferences(replacements, in: context)
        }
        return Outcome(survivors: survivors, removedItemIDs: removedItemIDs)
    }

    /// The oldest row wins, so the copy the user has had longest keeps its
    /// identity. CloudKit stores dates at millisecond precision, so the
    /// comparison uses whole seconds to agree on every device, and the UUID
    /// breaks ties.
    private static func isPreferred(
        _ lhs: ExerciseCatalogItem,
        over rhs: ExerciseCatalogItem
    ) -> Bool {
        let lhsSecond = lhs.createdAt.timeIntervalSinceReferenceDate.rounded(.down)
        let rhsSecond = rhs.createdAt.timeIntervalSinceReferenceDate.rounded(.down)
        if lhsSecond != rhsSecond {
            return lhsSecond < rhsSecond
        }
        return lhs.id.uuidString < rhs.id.uuidString
    }

    /// Keeps a personal value from the removed row when the kept row still
    /// has the bundled default for it.
    private static func absorb(
        _ duplicate: ExerciseCatalogItem,
        into keeper: ExerciseCatalogItem
    ) {
        keeper.isFavorite = keeper.isFavorite || duplicate.isFavorite
        if keeper.oneRepMax == nil {
            keeper.oneRepMax = duplicate.oneRepMax
        }
        guard let catalogID = keeper.catalogID,
              let record = CatalogData.record(forCatalogID: catalogID)
        else { return }
        if keeper.defaultWeight == record.defaultWeightValue {
            keeper.defaultWeight = duplicate.defaultWeight
        }
        if keeper.defaultWeightKg == record.defaultWeightKgValue {
            keeper.defaultWeightKg = duplicate.defaultWeightKg
        }
        if keeper.defaultDuration == record.defaultDurationValue {
            keeper.defaultDuration = duplicate.defaultDuration
        }
    }

    private static func repointReferences(
        _ replacements: [UUID: UUID],
        in context: ModelContext
    ) throws {
        let exercises = try context.fetch(FetchDescriptor<Exercise>(
            predicate: #Predicate { $0.catalogItemID != nil }
        ))
        for exercise in exercises {
            if let id = exercise.catalogItemID, let keeperID = replacements[id] {
                exercise.catalogItemID = keeperID
            }
        }
        let templateExercises = try context.fetch(FetchDescriptor<TemplateExercise>(
            predicate: #Predicate { $0.catalogItemID != nil }
        ))
        for exercise in templateExercises {
            if let id = exercise.catalogItemID, let keeperID = replacements[id] {
                exercise.catalogItemID = keeperID
            }
        }
    }
}
