//
//  CatalogLaunchReconciler.swift
//  vivobody
//
//  Launch-time SwiftData reconciliation for bundled exercises. Generated
//  CatalogData remains source truth for canonical identity and movement fields;
//  custom rows and user-owned logging defaults remain untouched.
//

import Foundation
import SwiftData

nonisolated struct CatalogReconciliationResult: Equatable {
    let didReconcile: Bool
    let removedItemIDs: [UUID]
    let insertedItemCount: Int
    let reconciledItemCount: Int

    static let unchanged = CatalogReconciliationResult(
        didReconcile: false,
        removedItemIDs: [],
        insertedItemCount: 0,
        reconciledItemCount: 0
    )
}

nonisolated enum CatalogLaunchReconciler {
    /// The fixed-size bundled fingerprint makes this check cheap enough to use
    /// while constructing AppRoot. A match means no JSON decode, fetch, or save
    /// is needed and the main app can render immediately.
    static func requiresReconciliation(
        defaults: UserDefaults = .standard,
        catalogFingerprint: String = CatalogData.sourceFingerprint
    ) -> Bool {
        defaults.string(forKey: SettingsKey.catalogReconciliationFingerprint)
            != catalogFingerprint
    }

    /// Reconcile bundled rows in one rollback-safe transaction. The typed
    /// result lets AppRoot defer Spotlight cleanup until after this returns,
    /// which means no search side effect can precede the successful commit.
    static func reconcile(
        in context: ModelContext,
        defaults: UserDefaults = .standard,
        now: Date = Date(),
        catalogFingerprint: String = CatalogData.sourceFingerprint,
        saveChanges: (ModelContext) throws -> Void = { context in
            try context.saveOrRollback()
        }
    ) throws -> CatalogReconciliationResult {
        guard requiresReconciliation(
            defaults: defaults,
            catalogFingerprint: catalogFingerprint
        ) else {
            return .unchanged
        }

        let descriptor = FetchDescriptor<ExerciseCatalogItem>(
            predicate: #Predicate { !$0.isUserCreated }
        )
        let existing = try context.fetch(descriptor)
        let hiddenIDs = CatalogDeletionTombstones.ids(in: defaults)
        let recordsByID = Dictionary(
            uniqueKeysWithValues: CatalogData.records.map { ($0.catalogID, $0) }
        )
        let collapsed = try CatalogSyncMerger.collapse(
            existing,
            hiddenIDs: hiddenIDs,
            in: context
        )
        var retainedIDs: Set<String> = []
        var removedIDs = collapsed.removedItemIDs
        var reconciledCount = 0

        for item in collapsed.survivors {
            guard let catalogID = item.catalogID, let record = recordsByID[catalogID] else {
                removedIDs.append(item.id)
                context.delete(item)
                continue
            }
            retainedIDs.insert(catalogID)
            item.applyCanonicalCatalogFields(from: record)
            reconciledCount += 1
        }

        var insertedCount = 0
        for (index, record) in CatalogData.records.enumerated()
            where !retainedIDs.contains(record.catalogID)
            && !hiddenIDs.contains(record.catalogID)
        {
            context.insert(
                ExerciseCatalogItem(
                    record: record,
                    createdAt: now.addingTimeInterval(Double(index) * 0.001)
                )
            )
            insertedCount += 1
        }

        do {
            try saveChanges(context)
        } catch {
            // The live path already rolls back through saveOrRollback; this
            // also makes an injected failure obey the same atomic contract.
            context.rollback()
            throw error
        }
        defaults.set(catalogFingerprint, forKey: SettingsKey.catalogReconciliationFingerprint)
        return CatalogReconciliationResult(
            didReconcile: true,
            removedItemIDs: removedIDs,
            insertedItemCount: insertedCount,
            reconciledItemCount: reconciledCount
        )
    }

    /// A store reset or fallback invalidates the external cache token so the
    /// next launch cannot mistake an empty replacement store for a reconciled
    /// one.
    static func invalidate(in defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: SettingsKey.catalogReconciliationFingerprint)
    }
}

/// Owns the context used for launch reconciliation. AppRoot invokes it from
/// a detached task so the synchronous transaction stays off the main thread.
@ModelActor
actor CatalogReconciliationStore {
    func reconcile() throws -> CatalogReconciliationResult {
        assert(!Thread.isMainThread, "Catalog reconciliation must run off the main thread.")
        return try CatalogLaunchReconciler.reconcile(in: modelContext)
    }

    /// Runs after changes arrive from another device. Returns the IDs of
    /// removed rows so Spotlight can drop them.
    func collapseSyncedDuplicates() throws -> [UUID] {
        let items = try modelContext.fetch(FetchDescriptor<ExerciseCatalogItem>(
            predicate: #Predicate { !$0.isUserCreated }
        ))
        let outcome = try CatalogSyncMerger.collapse(
            items,
            hiddenIDs: CatalogDeletionTombstones.ids(),
            in: modelContext
        )
        guard !outcome.removedItemIDs.isEmpty else { return [] }
        try modelContext.saveOrRollback()
        AppDiagnostics.catalogSyncMerged(removedCount: outcome.removedItemIDs.count)
        return outcome.removedItemIDs
    }
}

private extension ExerciseCatalogItem {
    /// Restore source-owned fields without overwriting personal logging
    /// defaults, favorites, measured 1RM, install-local identity, or dates.
    func applyCanonicalCatalogFields(from record: CatalogRecord) {
        catalogID = record.catalogID
        familyID = record.familyID
        name = record.name
        group = record.group
        defaultReps = record.reps
        trackingMode = record.trackingMode
        modality = record.modality
        loadMode = record.loadMode
        bodyweightFraction = record.bodyweightFraction
        equipment = record.equipment
        mechanic = record.mechanic
        trainingRole = record.trainingRole
        pattern = record.pattern
        direction = record.direction
        planes = record.planes
        laterality = record.laterality
        aliases = record.aliases
        execution = record.execution
        muscleInvolvementSnapshot = record.muscleInvolvement.snapshot
    }
}
