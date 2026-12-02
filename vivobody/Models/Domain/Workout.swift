//
//  Workout.swift
//  vivobody
//
//  Persistent domain model. Three @Model classes wired up via
//  @Relationship: WorkoutSession owns Exercises, each Exercise owns
//  WorkoutSets. Cascade-delete propagates from session down. The
//  in-flight session is saved as a SwiftData draft while the user is
//  working; archive stamps completedAt so history queries can see it.
//

import SwiftData
import SwiftUI
import VivoKit

// MARK: - Muscle group

/// Stored as the raw value on `Exercise`; exposed as `Exercise.group`.
/// Display name and accent color are derived per case — no need to
/// persist them.
nonisolated enum MuscleGroup: String, Codable, Hashable, CaseIterable {
    case chest, back, shoulders, legs, arms, core

    var displayName: String {
        switch self {
        case .chest: "Chest"
        case .back: "Back"
        case .shoulders: "Shoulders"
        case .legs: "Legs"
        case .arms: "Arms"
        case .core: "Core"
        }
    }

    /// Neutral marker tint for muscle-group affordances. Deliberately
    /// a single grayscale value for every group: the app has ONE
    /// accent (Volt), and muscle identity is carried by the text
    /// label, not a rainbow of dots. Kept as a property so existing
    /// call sites (dots, chips, calendar) compile while the screens
    /// migrate to text-only group labels.
    var accent: Color {
        Ink.tertiary
    }
}

// MARK: - Tracking mode

/// How an exercise's sets are measured. Most lifts are `reps`
/// (weight × reps); isometric / timed work (plank, dead hang,
/// timed carries) is `duration` — a timed interval in seconds, with
/// weight still optional (weighted plank, loaded carry). Stored as
/// a raw value on the catalog item, the template exercise, and the
/// session exercise so the enum can evolve without migrations.
nonisolated enum TrackingMode: String, Codable, Hashable, CaseIterable {
    case reps
    case duration

    var displayName: String {
        switch self {
        case .reps: "Reps"
        case .duration: "Time"
        }
    }
}

// MARK: - Exercise

/// One exercise within a session. Holds its plan parameters AND the
/// actual logged sets. SwiftData manages the relationship from both
/// sides — appending to `session.exercises` automatically sets
/// `exercise.session`, and vice versa.
@Model
final class Exercise: Identifiable {
    #Index<Exercise>([\.name], [\.catalogID], [\.catalogItemID])
    var id: UUID = UUID()
    var name: String = ""
    var catalogItemID: UUID? = nil

    /// Stable bundled-catalog identity copied at pick time. Nil for
    /// user-created exercises; `catalogItemID` remains the local-store
    /// reference used by settings and in-place catalog edits.
    var catalogID: String? = nil

    /// Stable compiled movement-family identity copied at pick time.
    var familyID: String? = nil

    var muscleGroupRaw: String = MuscleGroup.chest.rawValue
    var plannedSets: Int = 3
    var plannedReps: Int = 8
    var plannedWeight: Double = 0

    /// Snapshot of the catalog item's categorical muscle roles at
    /// pick-time. This keeps custom/renamed/deleted catalog exercises
    /// contributing to analytics even when their display name changes.
    var muscleInvolvementSnapshot: [String: Double] = [:]

    /// Pick-time movement classification. All raw fields are optional
    /// so a row without a snapshot remains honestly unknown rather than
    /// inheriting catalog-editor defaults. Pattern and direction can
    /// also be nil within an otherwise complete snapshot.
    var equipmentRaw: String? = nil
    var mechanicRaw: String? = nil
    var trainingRoleRaw: String? = nil
    var patternRaw: String? = nil
    var directionRaw: String? = nil
    /// Canonical one-or-more plane components copied at pick time.
    var planeRaws: [String] = []
    var lateralityRaw: String? = nil

    /// How this exercise is measured — reps or a timed hold. Stored
    /// as a raw value; defaulted so existing data reads as reps with
    /// no migration. Copied from the catalog/template at pick-time.
    var trackingModeRaw: String = TrackingMode.reps.rawValue

    /// Pick-time analytics semantics. These are snapshots so catalog
    /// edits cannot silently reinterpret completed sessions.
    var modalityRaw: String = ExerciseModality.dynamicStrength.rawValue
    var loadModeRaw: String = ExerciseLoadMode.external.rawValue
    var bodyweightFraction: Double = 0

    /// Planned hold length (seconds) for `.duration` exercises.
    /// Mirrors `plannedReps` for the timed case; ignored when the
    /// mode is `.reps`. Additive defaulted field — no migration.
    var plannedDuration: TimeInterval = 0

    /// Stable position within the parent session. Used to render
    /// exercises in the order the user planned them; SwiftData
    /// relationships don't guarantee array order on their own.
    var sortOrder: Int = 0

    /// Superset membership. Adjacent exercises sharing the same ID
    /// form one group and alternate round-by-round during the active
    /// workout (see Superset.swift for the choreography). Nil = a
    /// normal straight-sets exercise. Additive defaulted field — no
    /// migration.
    var supersetID: UUID? = nil

    /// Back-pointer to the owning session. Auto-managed by the
    /// inverse relationship declared on `WorkoutSession.exercises`.
    var session: WorkoutSession?

    /// The actual logged sets for this exercise. Cascade-deletes when
    /// the exercise (or its session) is removed. Stored as optional
    /// because CloudKit mirroring requires optional relationships.
    @Relationship(deleteRule: .cascade, originalName: "sets", inverse: \WorkoutSet.exercise)
    var storedSets: [WorkoutSet]? = []

    var sets: [WorkoutSet] {
        get { storedSets ?? [] }
        set { storedSets = newValue }
    }

    /// Computed accessor for the muscle group enum. Lets the rest of
    /// the app treat `exercise.group` like a normal property while we
    /// store the raw value for persistence.
    var group: MuscleGroup {
        get { MuscleGroup(rawValue: muscleGroupRaw) ?? .chest }
        set { muscleGroupRaw = newValue.rawValue }
    }

    /// Whether sets of this exercise carry a reps-in-reserve rating.
    var tracksRIR: Bool {
        trackingMode == .reps && modality == .dynamicStrength
    }

    /// Computed accessor for the tracking-mode enum.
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

    /// Muscles worked by categorical role — a pure decode of the
    /// canonical pick-time snapshot.
    var muscleInvolvement: Muscle.Involvement {
        Muscle.Involvement(snapshot: muscleInvolvementSnapshot)
    }

    /// Snapshotted movement metadata wins over name lookup so custom
    /// exercises and renamed catalog entries remain classifiable.
    /// Rows with no snapshot retain the bundled-name fallback.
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

    /// Sets returned in their stable order. Used everywhere the UI
    /// needs to enumerate set rows.
    var orderedSets: [WorkoutSet] {
        sets.sorted { $0.sortOrder < $1.sortOrder }
    }

    init(
        id: UUID = UUID(),
        name: String,
        catalogItemID: UUID? = nil,
        catalogID: String? = nil,
        familyID: String? = nil,
        group: MuscleGroup,
        plannedSets: Int = 3,
        plannedReps: Int = 8,
        plannedWeight: Double,
        muscleInvolvement: Muscle.Involvement? = nil,
        classification: ExerciseClassification? = nil,
        trackingMode: TrackingMode = .reps,
        modality: ExerciseModality = .dynamicStrength,
        loadMode: ExerciseLoadMode = .external,
        bodyweightFraction: Double = 0,
        plannedDuration: TimeInterval = 0,
        sortOrder: Int = 0
    ) {
        self.id = id
        self.name = name
        self.catalogItemID = catalogItemID
        self.catalogID = catalogID
        self.familyID = familyID
        self.muscleGroupRaw = group.rawValue
        self.plannedSets = plannedSets
        self.plannedReps = plannedReps
        let normalizedWeight = ExerciseResistanceCapability.normalizedWeight(
            plannedWeight,
            loadMode: loadMode,
            equipment: classification?.equipment
        )
        self.plannedWeight = normalizedWeight
        self.muscleInvolvementSnapshot = (muscleInvolvement ?? Muscle.involvement(forExerciseNamed: name)).snapshot
        self.equipmentRaw = classification?.equipment.rawValue
        self.mechanicRaw = classification?.mechanic.rawValue
        self.trainingRoleRaw = classification?.trainingRole?.rawValue
        self.patternRaw = classification?.pattern?.rawValue
        self.directionRaw = classification?.direction?.rawValue
        self.planeRaws = classification?.planes.map(\.rawValue) ?? []
        self.lateralityRaw = classification?.laterality.rawValue
        self.trackingModeRaw = trackingMode.rawValue
        self.modalityRaw = modality.rawValue
        self.loadModeRaw = loadMode.rawValue
        self.bodyweightFraction = max(0, min(bodyweightFraction, 1))
        self.plannedDuration = plannedDuration
        self.sortOrder = sortOrder

        // Pre-populate the planned sets. They start uncompleted at
        // the plan's weight/reps/duration and get updated in-place as
        // the user adjusts the scrubbers and taps complete.
        for i in 0 ..< plannedSets {
            let set = WorkoutSet(
                weight: normalizedWeight,
                reps: plannedReps,
                duration: plannedDuration,
                sortOrder: i,
                plannedWeight: normalizedWeight,
                plannedReps: plannedReps,
                plannedDuration: plannedDuration
            )
            self.sets.append(set)
        }
    }
}

// MARK: - Set

/// One logged set within an exercise. The unit of completion.
@Model
final class WorkoutSet: Identifiable {
    var id: UUID = UUID()
    var weight: Double = 0
    var reps: Int = 0

    /// Held interval (seconds) for sets on a `.duration` exercise.
    /// Zero for the reps case. Additive defaulted field — no
    /// migration; the owning exercise's `trackingMode` decides which
    /// of `reps` / `duration` is the source of truth for this set.
    var duration: TimeInterval = 0

    var isCompleted: Bool = false

    /// Shared eligibility gate for performance-oriented analytics.
    var isAnalyticsEligible: Bool {
        isCompleted
    }

    /// Reps in reserve — how many more reps the lifter felt they had
    /// left at the end of this set. The session-logged read on how
    /// hard the set was pushed: 0 = trained to failure, 5 = many left
    /// in the tank. Clamped to a 0…5 scale (the usable RIR range;
    /// beyond that the self-estimate is noise). Defaults to 2, the
    /// standard hypertrophy target. Additive defaulted field — no
    /// migration. Only meaningful for `.reps` exercises; left at the
    /// default and ignored for timed holds.
    var repsInReserve: Int = 2

    /// Whether the lifter explicitly set `repsInReserve` for this set.
    /// `repsInReserve` defaults to 2 and has no "unset" value of its
    /// own, so a freshly-spawned set is indistinguishable from one the
    /// user deliberately rated as RIR 2. This flag — flipped true only
    /// when the RIR control is actually touched — lets effort stats
    /// (sets-to-failure, intensity trends, RIR consistency, etc.)
    /// count only real readings and report honest coverage. Stays
    /// false for `.duration` holds, which carry no RIR. Additive
    /// defaulted field — no migration.
    var rirLogged: Bool = false

    /// Stable position within the parent exercise.
    var sortOrder: Int = 0

    /// The planned target this set was spawned from — the template's
    /// per-set prescription, or the previous session's logged value
    /// for a fresh copy — captured at spawn time so it survives the
    /// in-place edits that overwrite `weight`/`reps`/`duration` as the
    /// user logs the actual set. Zero means "no plan was recorded":
    /// pre-snapshot data, or an ad-hoc set added mid-workout. Enables
    /// exact planned-vs-actual adherence even for pyramid / per-set
    /// programming, where the owning Exercise's uniform `planned*`
    /// fields only reflect the first set. Additive defaulted fields —
    /// no migration.
    var plannedWeight: Double = 0
    var plannedReps: Int = 0
    var plannedDuration: TimeInterval = 0

    /// Back-pointer to the owning exercise. Auto-managed by the
    /// inverse relationship on `Exercise.sets`.
    var exercise: Exercise?

    init(
        id: UUID = UUID(),
        weight: Double,
        reps: Int,
        duration: TimeInterval = 0,
        isCompleted: Bool = false,
        repsInReserve: Int = 2,
        rirLogged: Bool = false,
        sortOrder: Int = 0,
        plannedWeight: Double = 0,
        plannedReps: Int = 0,
        plannedDuration: TimeInterval = 0
    ) {
        self.id = id
        self.weight = weight
        self.reps = reps
        self.duration = duration
        self.isCompleted = isCompleted
        self.repsInReserve = repsInReserve
        self.rirLogged = rirLogged
        self.sortOrder = sortOrder
        self.plannedWeight = plannedWeight
        self.plannedReps = plannedReps
        self.plannedDuration = plannedDuration
    }
}

extension WorkoutSet {
    /// True when both sets were spawned from the same planned
    /// prescription. Zero-valued plans (ad-hoc sets, pre-snapshot
    /// data) compare equal to each other, which is the desired
    /// behavior: they carry no deliberate per-set programming that
    /// needs protecting.
    func sharesPlan(with other: WorkoutSet) -> Bool {
        plannedWeight == other.plannedWeight
            && plannedReps == other.plannedReps
            && plannedDuration == other.plannedDuration
    }
}

// MARK: - Set display

extension Exercise {
    /// Compact, mode-aware label for one set's logged/planned metric,
    /// with the weight value carried in the user's unit (no unit
    /// suffix — callers append it where they want it):
    ///   • reps     → "135 x 8"
    ///   • duration → "0:45", or "25 x 0:45" when the hold is loaded.
    /// The single source of truth for how a set reads across the
    /// summary, history, picker, and detail surfaces.
    func setLabel(_ set: WorkoutSet, unit: WeightUnit) -> String {
        SetSpecFormatter.format(
            weight: trackedWeight(set.weight),
            reps: set.reps,
            duration: set.duration,
            trackingMode: trackingMode,
            loadMode: loadMode,
            unit: unit
        )
    }
}

extension WorkoutSession {
    /// Display label for an exercise's representative top set,
    /// mode-aware. Nil when nothing's been completed yet.
    func topSetLabel(for exercise: Exercise, unit: WeightUnit) -> String? {
        guard let top = topSet(for: exercise) else { return nil }
        return exercise.setLabel(top, unit: unit)
    }
}

// MARK: - Fresh exercise factories and sample data

/// Factories used to populate new workout drafts, plus the preview
/// sample plan. Every method returns fresh @Model instances that are
/// not inserted into a context; callers attach them to a session.
extension Exercise {
    /// Build a replacement row for an active session without accepting the
    /// source Exercise as input. Candidate metadata and working values can
    /// therefore come only from the selected catalog item and its compatible
    /// completed history; the controller separately restores session structure.
    static func replacement(
        from item: ExerciseCatalogItem,
        history summary: ExerciseHistorySummary?,
        requestedSetCount: Int,
        sortOrder: Int
    ) -> Exercise {
        let exercise = Exercise(from: item, sortOrder: sortOrder)
        let compatibleHistory = summary?.mostRecentInstance(
            matching: item.performanceSignature
        )?.completedSetPrescription ?? []
        let fallback = ExerciseSetPrescription(
            weight: item.defaultWeightSeed,
            reps: item.defaultReps,
            duration: item.defaultDuration
        )
        let first = compatibleHistory.first ?? fallback
        // A replacement must remain actionable. Live relationship rows are
        // authoritative at the controller boundary; this final floor also
        // recovers malformed legacy exercises with no live or planned rows.
        let setCount = max(1, requestedSetCount)

        exercise.sets.removeAll()
        exercise.plannedSets = setCount
        exercise.plannedWeight = exercise.trackedWeight(first.weight)
        exercise.plannedReps = first.reps
        exercise.plannedDuration = first.duration
        for index in 0 ..< setCount {
            let seed = compatibleHistory.isEmpty
                ? fallback
                : compatibleHistory[min(index, compatibleHistory.count - 1)]
            exercise.sets.append(
                WorkoutSet(
                    weight: exercise.trackedWeight(seed.weight),
                    reps: seed.reps,
                    duration: seed.duration,
                    sortOrder: index,
                    plannedWeight: exercise.trackedWeight(seed.weight),
                    plannedReps: seed.reps,
                    plannedDuration: seed.duration
                )
            )
        }
        return exercise
    }

    /// Build a fresh exercise from a catalog selection. When the user
    /// has logged the same exercise before, mirror that most recent
    /// set structure and working values; otherwise use catalog
    /// defaults. Shared by the first-pick and mid-workout add paths so
    /// starting fresh never changes the seed values users expect.
    static func fresh(
        from item: ExerciseCatalogItem,
        history summary: ExerciseHistorySummary?,
        sortOrder: Int
    ) -> Exercise {
        guard let prescription = summary?.mostRecentInstance.setPrescription,
              !prescription.isEmpty
        else {
            return Exercise(from: item, sortOrder: sortOrder)
        }

        let exercise = Exercise(from: item, sortOrder: sortOrder)
        exercise.sets.removeAll()
        exercise.plannedSets = prescription.count
        exercise.plannedReps = prescription[0].reps
        exercise.plannedWeight = exercise.trackedWeight(prescription[0].weight)
        exercise.plannedDuration = prescription[0].duration
        for (index, source) in prescription.enumerated() {
            exercise.sets.append(
                WorkoutSet(
                    weight: exercise.trackedWeight(source.weight),
                    reps: source.reps,
                    duration: source.duration,
                    isCompleted: false,
                    sortOrder: index,
                    plannedWeight: exercise.trackedWeight(source.weight),
                    plannedReps: source.reps,
                    plannedDuration: source.duration
                )
            )
        }
        return exercise
    }

    /// Build a fresh, ready-to-start exercise from a previously-logged
    /// one. Same name, group, sort-order, and a separate WorkoutSet
    /// per source set (preserving each set's individual weight/reps —
    /// straight-set workouts and pyramid sets both round-trip). All
    /// `isCompleted` flags are reset so the new exercise reads as a
    /// clean plan. The returned instance is NOT inserted into any
    /// context — wire it into a WorkoutSession and let the session
    /// draft/archive flow handle persistence.
    static func freshCopy(of source: Exercise) -> Exercise {
        let sourceSets = source.orderedSets
        let firstSet = sourceSets.first
        // Pass plannedSets: 0 so the initializer doesn't auto-populate
        // a uniform set list — we want the exact per-set values from
        // the source, including any variation across sets.
        let copy = Exercise(
            name: source.name,
            catalogItemID: source.catalogItemID,
            catalogID: source.catalogID,
            familyID: source.familyID,
            group: source.group,
            plannedSets: 0,
            plannedReps: firstSet?.reps ?? source.plannedReps,
            plannedWeight: source.trackedWeight(
                firstSet?.weight ?? source.plannedWeight
            ),
            muscleInvolvement: source.muscleInvolvement,
            classification: source.classification,
            trackingMode: source.trackingMode,
            modality: source.modality,
            loadMode: source.loadMode,
            bodyweightFraction: source.bodyweightFraction,
            plannedDuration: firstSet?.duration ?? source.plannedDuration,
            sortOrder: source.sortOrder
        )
        copy.supersetID = source.supersetID
        for (i, sourceSet) in sourceSets.enumerated() {
            copy.sets.append(
                WorkoutSet(
                    weight: source.trackedWeight(sourceSet.weight),
                    reps: sourceSet.reps,
                    duration: sourceSet.duration,
                    isCompleted: false,
                    sortOrder: i,
                    plannedWeight: source.trackedWeight(sourceSet.weight),
                    plannedReps: sourceSet.reps,
                    plannedDuration: sourceSet.duration
                )
            )
        }
        return copy
    }

    static func samplePlan() -> [Exercise] {
        let templates: [(name: String, group: MuscleGroup, sets: Int, reps: Int, weight: Double)] = [
            ("Barbell Bench Press", .chest, 3, 8, 135),
            ("Barbell Bent-Over Row", .back, 3, 8, 115),
            ("Dumbbell Shoulder Press", .shoulders, 3, 8, 95),
            ("Barbell Back Squat", .legs, 3, 8, 185),
        ]
        return templates.enumerated().map { i, t in
            Exercise(
                name: t.name,
                group: t.group,
                plannedSets: t.sets,
                plannedReps: t.reps,
                plannedWeight: t.weight,
                sortOrder: i
            )
        }
    }
}
