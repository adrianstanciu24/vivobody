import Foundation

nonisolated struct TrainingPrint {
    private(set) var seed: UInt64 = 0
    private(set) var grain: UInt64 = 0
    private(set) var closeIntervals = 0
    private(set) var sets: [MuscleGroup: Int] = [:]
    private(set) var records = 0

    private var firstID: UUID?

    mutating func include(_ session: AnalyticsSessionSnapshot, previous: Date?, first: Date?) -> Int {
        let stamp = UInt64(bitPattern: Int64((session.date.timeIntervalSince1970 * 1000).rounded()))
        if let previous {
            if session.date.timeIntervalSince(previous) <= 8 * 86400 {
                closeIntervals += 1
            }
        }
        if first == nil || (first == session.date && session.id.uuidString < (firstID?.uuidString ?? "")) {
            firstID = session.id
            // The persisted workout ID distinguishes identical start dates. Swift's
            // Hasher changes between launches, so mix the bytes explicitly.
            seed = withUnsafeBytes(of: session.id.uuid) { bytes in
                bytes.reduce(stamp) { ($0 ^ UInt64($1)) &* 1_099_511_628_211 }
            }
        }
        grain &+= stamp &* 11_400_714_819_323_198_485
        var total = 0
        for exercise in session.exercises {
            let count = exercise.sets.count(where: \.isCompleted)
            sets[exercise.group, default: 0] += count
            total += count
        }
        return total
    }

    mutating func includeRecords(_ progress: [ExerciseProgress]) {
        records = progress.count(where: { $0.recordPoint != nil })
    }
}
