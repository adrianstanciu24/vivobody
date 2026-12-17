//
//  Persistence.swift
//  vivobody
//
//  The versioned SwiftData schema, migration plan, production container
//  factory, and storage-health state. SchemaV1 through SchemaV3 freeze earlier model
//  graphs; every future model change must add a new version and migration stage.
//

import Foundation
import SwiftData

enum VivobodySchemaV1: VersionedSchema {
    static var versionIdentifier: Schema.Version {
        Schema.Version(1, 0, 0)
    }

    static var models: [any PersistentModel.Type] {
        [
            WorkoutSession.self,
            Exercise.self,
            WorkoutSet.self,
            WorkoutTemplate.self,
            TemplateExercise.self,
            TemplateSet.self,
            ExerciseCatalogItem.self,
            BodyWeightEntry.self,
        ]
    }
}

enum VivobodySchemaV2: VersionedSchema {
    static var versionIdentifier: Schema.Version {
        Schema.Version(2, 0, 0)
    }

    static var models: [any PersistentModel.Type] {
        [
            VivobodySchemaV1.WorkoutSession.self,
            VivobodySchemaV1.Exercise.self,
            VivobodySchemaV1.WorkoutSet.self,
            WorkoutTemplate.self,
            TemplateExercise.self,
            TemplateSet.self,
            VivobodySchemaV1.ExerciseCatalogItem.self,
            VivobodySchemaV1.BodyWeightEntry.self,
        ]
    }
}

/// V3 makes every to-many relationship optional in storage,
/// which CloudKit mirroring requires.
enum VivobodySchemaV3: VersionedSchema {
    static var versionIdentifier: Schema.Version {
        Schema.Version(3, 0, 0)
    }

    static var models: [any PersistentModel.Type] {
        [
            WorkoutSession.self,
            Exercise.self,
            WorkoutSet.self,
            WorkoutTemplate.self,
            TemplateExercise.self,
            TemplateSet.self,
            ExerciseCatalogItem.self,
            BodyWeightEntry.self,
        ]
    }
}

enum VivobodySchemaV4: VersionedSchema {
    static var versionIdentifier: Schema.Version {
        Schema.Version(4, 0, 0)
    }

    static var models: [any PersistentModel.Type] {
        [
            WorkoutSession.self,
            Exercise.self,
            WorkoutSet.self,
            WorkoutTemplate.self,
            TemplateExercise.self,
            TemplateSet.self,
            ExerciseCatalogItem.self,
            BodyWeightEntry.self,
        ]
    }
}

enum VivobodyMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] {
        [VivobodySchemaV1.self, VivobodySchemaV2.self, VivobodySchemaV3.self, VivobodySchemaV4.self]
    }

    static var stages: [MigrationStage] {
        [
            .lightweight(fromVersion: VivobodySchemaV1.self, toVersion: VivobodySchemaV2.self),
            .lightweight(fromVersion: VivobodySchemaV2.self, toVersion: VivobodySchemaV3.self),
            .lightweight(fromVersion: VivobodySchemaV3.self, toVersion: VivobodySchemaV4.self),
        ]
    }
}

enum VivobodyStore {
    static var schema: Schema {
        Schema(versionedSchema: VivobodySchemaV4.self)
    }

    /// Whether the production store mirrors into the user's private iCloud
    /// database. Deterministic DEBUG launches reset and reseed the store, so
    /// they stay local instead of pushing those deletions to iCloud.
    static var mirrorsToICloud: Bool {
        #if DEBUG
            let route = UITestSupport.route()
            return route.resetRequest == nil
                && route.manualFixture == nil
                && route.launchSteps.isEmpty
        #else
            true
        #endif
    }

    /// Creates the normal named container used by the app, including its
    /// in-memory recovery configuration. Keep container construction here so
    /// tests cannot accidentally validate a different schema or option set.
    /// The CloudKit database is always explicit: once the app has the iCloud
    /// entitlement, SwiftData's `.automatic` default would mirror any store.
    static func makeContainer(
        named name: String,
        isStoredInMemoryOnly: Bool,
        mirrorsToICloud: Bool = false
    ) throws -> ModelContainer {
        let schema = schema
        let configuration = ModelConfiguration(
            name,
            schema: schema,
            isStoredInMemoryOnly: isStoredInMemoryOnly,
            cloudKitDatabase: mirrorsToICloud && !isStoredInMemoryOnly
                ? .private(CloudSyncContainer.identifier)
                : .none
        )
        return try ModelContainer(
            for: schema,
            migrationPlan: VivobodyMigrationPlan.self,
            configurations: [configuration]
        )
    }

    /// Opens an explicit on-disk store. The SchemaV1 contract copies its
    /// checked-in baseline to a temporary URL, then reopens that copy through
    /// the production migration plan without mutating the baseline.
    static func makeContainer(at url: URL) throws -> ModelContainer {
        let schema = schema
        let configuration = ModelConfiguration(
            "vivobody",
            schema: schema,
            url: url,
            allowsSave: true,
            cloudKitDatabase: .none
        )
        return try ModelContainer(
            for: schema,
            migrationPlan: VivobodyMigrationPlan.self,
            configurations: [configuration]
        )
    }
}

/// Set to true when the on-disk store couldn't be opened and the app fell
/// back to an in-memory container. AppRoot surfaces a warning instead of
/// silently allowing work that cannot be persisted.
@MainActor
final class StorageHealth {
    static let shared = StorageHealth()
    var didFallbackToInMemory = false
    private init() {}
}
