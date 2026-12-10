//
//  StoredExerciseSemantics.swift
//  vivobody
//
//  Typed accessors over the raw load and classification columns that the
//  catalog, template, and workout exercise models store identically.
//

import Foundation

/// A model that stores tracking mode, modality, and load mode as raw
/// strings so unknown values decode to safe defaults instead of failing.
nonisolated protocol StoredLoadSemantics: AnyObject {
    var trackingModeRaw: String { get set }
    var modalityRaw: String { get set }
    var loadModeRaw: String { get set }
    var bodyweightFraction: Double { get }
}

nonisolated extension StoredLoadSemantics {
    var trackingMode: TrackingMode {
        get { TrackingMode(rawValue: trackingModeRaw) ?? .reps }
        set { trackingModeRaw = newValue.rawValue }
    }

    var modality: ExerciseModality {
        get { ExerciseModality(rawValue: modalityRaw) ?? .dynamicStrength }
        set { modalityRaw = newValue.rawValue }
    }

    var loadMode: ExerciseLoadMode {
        get { ExerciseLoadMode(rawValue: loadModeRaw) ?? .external }
        set { loadModeRaw = newValue.rawValue }
    }

    var loadProfile: ExerciseLoadProfile {
        ExerciseLoadProfile(mode: loadMode, bodyweightFraction: bodyweightFraction)
    }
}

/// A pick-time movement classification copied into a template or workout
/// row. Every raw field is optional so a row without a snapshot stays
/// honestly unknown instead of inheriting catalog-editor defaults.
nonisolated protocol StoredClassificationSnapshot: AnyObject {
    var name: String { get }
    var equipmentRaw: String? { get set }
    var mechanicRaw: String? { get set }
    var trainingRoleRaw: String? { get set }
    var patternRaw: String? { get set }
    var directionRaw: String? { get set }
    var planeRaws: [String] { get set }
    var lateralityRaw: String? { get set }
}

nonisolated extension StoredClassificationSnapshot {
    /// The snapshot wins over name lookup so custom and renamed exercises
    /// stay classifiable. Rows with no snapshot fall back to the bundled
    /// classification for their name, as they did before it was stored.
    var classification: ExerciseClassification? {
        ExerciseClassification(
            equipmentRaw: equipmentRaw,
            mechanicRaw: mechanicRaw,
            trainingRoleRaw: trainingRoleRaw,
            patternRaw: patternRaw,
            directionRaw: directionRaw,
            planeRaws: planeRaws,
            lateralityRaw: lateralityRaw
        ) ?? ExerciseClassification.forExerciseNamed(name)
    }

    func storeClassificationSnapshot(_ classification: ExerciseClassification?) {
        equipmentRaw = classification?.equipment.rawValue
        mechanicRaw = classification?.mechanic.rawValue
        trainingRoleRaw = classification?.trainingRole?.rawValue
        patternRaw = classification?.pattern?.rawValue
        directionRaw = classification?.direction?.rawValue
        planeRaws = classification?.planes.map(\.rawValue) ?? []
        lateralityRaw = classification?.laterality.rawValue
    }
}

extension Exercise: StoredLoadSemantics, StoredClassificationSnapshot {}

extension TemplateExercise: StoredLoadSemantics, StoredClassificationSnapshot {}

extension ExerciseCatalogItem: StoredLoadSemantics {}
