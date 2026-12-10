//
//  ExerciseResistanceSemantics.swift
//  vivobody
//
//  Resistance capability and stable performance identity shared by catalog,
//  template, workout, history, and analytics boundaries.
//

import Foundation

/// The complete comparison contract captured by a custom exercise.
/// Catalog UUID alone is not enough: changing resistance interpretation makes
/// old loads physically non-interchangeable even when the record kind matches.
nonisolated struct ExercisePerformanceSignature: Hashable {
    private static let fractionScale = 10000.0

    let modality: ExerciseModality
    let trackingMode: TrackingMode
    let loadMode: ExerciseLoadMode
    let bodyweightFractionBasisPoints: Int
    let tracksResistance: Bool

    init(
        modality: ExerciseModality,
        trackingMode: TrackingMode,
        loadMode: ExerciseLoadMode,
        bodyweightFraction: Double,
        tracksResistance: Bool = true
    ) {
        self.modality = modality
        self.trackingMode = trackingMode
        self.loadMode = loadMode
        self.tracksResistance = tracksResistance
        let finiteFraction = bodyweightFraction.isFinite ? bodyweightFraction : 0
        let clampedFraction = max(0, min(finiteFraction, 1))
        bodyweightFractionBasisPoints = Int(
            (clampedFraction * Self.fractionScale).rounded()
        )
    }

    var performanceKind: PerformanceSemanticKind {
        modality.performanceSemanticKind(for: trackingMode, loadMode: loadMode)
    }

    var keyComponent: String {
        [
            performanceKind.rawValue,
            "modality=\(modality.rawValue)",
            "tracking=\(trackingMode.rawValue)",
            "load=\(loadMode.rawValue)",
            "bodyweightBps=\(bodyweightFractionBasisPoints)",
            "resistance=\(tracksResistance ? "tracked" : "untracked")",
        ].joined(separator: ":")
    }
}

nonisolated enum ExerciseIdentity {
    static func key(
        catalogID: String?,
        catalogItemID: UUID?,
        name: String,
        performanceSignature: ExercisePerformanceSignature? = nil
    ) -> String {
        if let catalogID, !catalogID.isEmpty {
            return "bundled:\(catalogID)"
        }
        if let catalogItemID {
            let base = "catalog:\(catalogItemID.uuidString)"
            guard let performanceSignature else { return base }
            return "\(base):performance:\(performanceSignature.keyComponent)"
        }
        return nameKey(name)
    }

    static func nameKey(_ name: String) -> String {
        "name:\(name.exerciseIdentityName)"
    }
}

extension String {
    nonisolated var exerciseIdentityName: String {
        lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

/// Anything that carries an exercise's load interpretation. The defaults
/// below keep resistance capability and performance identity identical
/// across catalog items, templates, drafts, and logged exercises.
nonisolated protocol ExerciseResistanceDescribing {
    var modality: ExerciseModality { get }
    var trackingMode: TrackingMode { get }
    var loadMode: ExerciseLoadMode { get }
    var bodyweightFraction: Double { get }
    var resistanceEquipment: Equipment? { get }
}

nonisolated extension ExerciseResistanceDescribing {
    /// False for fixtures such as unloaded bodyweight work and ab-wheel rollouts.
    /// Non-comparable bands retain the real resistance value entered by the user.
    var tracksResistance: Bool {
        ExerciseResistanceCapability.tracksResistance(
            loadMode: loadMode,
            equipment: resistanceEquipment
        )
    }

    func trackedWeight(_ weight: Double) -> Double {
        ExerciseResistanceCapability.normalizedWeight(
            weight,
            loadMode: loadMode,
            equipment: resistanceEquipment
        )
    }

    var performanceSignature: ExercisePerformanceSignature {
        ExercisePerformanceSignature(
            modality: modality,
            trackingMode: trackingMode,
            loadMode: loadMode,
            bodyweightFraction: bodyweightFraction,
            tracksResistance: tracksResistance
        )
    }

    var performanceSemanticKind: PerformanceSemanticKind {
        performanceSignature.performanceKind
    }
}

/// An exercise that points back at a catalog item, so its history key is
/// derived from that link rather than its own identity.
nonisolated protocol CatalogLinkedExercise: ExerciseResistanceDescribing {
    var name: String { get }
    var catalogID: String? { get }
    var catalogItemID: UUID? { get }
}

nonisolated extension CatalogLinkedExercise {
    var historyKey: String {
        ExerciseIdentity.key(
            catalogID: catalogID,
            catalogItemID: catalogItemID,
            name: name,
            performanceSignature: performanceSignature
        )
    }
}

nonisolated extension ExerciseCatalogItem: ExerciseResistanceDescribing {
    var resistanceEquipment: Equipment? {
        equipment
    }

    var historyKey: String {
        ExerciseIdentity.key(
            catalogID: catalogID,
            catalogItemID: id,
            name: name,
            performanceSignature: performanceSignature
        )
    }
}

nonisolated extension Exercise: CatalogLinkedExercise {
    var resistanceEquipment: Equipment? {
        classification?.equipment
    }

    func matchesCatalogItem(_ item: ExerciseCatalogItem) -> Bool {
        if let catalogID, let itemCatalogID = item.catalogID {
            return catalogID == itemCatalogID
        }
        if let catalogItemID {
            return catalogItemID == item.id
                && performanceSignature == item.performanceSignature
        }
        return false
    }
}

nonisolated extension TemplateExercise: CatalogLinkedExercise {
    var resistanceEquipment: Equipment? {
        classification?.equipment
    }
}
