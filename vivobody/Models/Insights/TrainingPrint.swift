//  TrainingPrint.swift
//  Turns completed workouts into the numbers that draw one person's fingerprint.

import Foundation

nonisolated struct TrainingPrint {
    /// Raise this when the drawing changes, so widgets replace their saved print.
    static let artworkVersion = 2

    /// Until the first workout replaces it, this centers the empty outline.
    private(set) var seed: UInt64 = 0x6000_FFFF_8000_8000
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

    /// The numbers behind one person's print, laid out for the shader.
    struct Ink {
        var seed: SIMD4<Float>
        var history: SIMD4<Float>
        var upper: SIMD4<Float>
        var lower: SIMD4<Float>
    }

    func ink(workouts: Int, totalSets: Int) -> Ink {
        func part(_ shift: Int) -> Float {
            Float((seed >> shift) & 0xFFFF) / 65535
        }
        func share(_ group: MuscleGroup) -> Float {
            Float(sets[group, default: 0]) / Float(max(1, totalSets))
        }
        // The logarithm lets each early workout widen the print visibly and still
        // leaves room to grow for a year of daily training.
        let reach = pow(min(1, log2(1 + Float(workouts)) / log2(1 + 365)), 1.25)
        let density = Float(workouts) / Float(workouts + 250)
        let intervals = Float(closeIntervals)
        let records = Float(records)
        return Ink(seed: [part(0), part(16), part(32), part(48)],
                   history: [reach, intervals / (intervals + 60), records / (records + 20), Float(grain >> 48) / 65535],
                   upper: [share(.chest), share(.back), share(.shoulders), density],
                   lower: [share(.legs), share(.arms), share(.core), 0])
    }

    var angle: Double {
        14 + Double(seed % 1200) / 100
    }

    mutating func includeRecords(_ progress: [ExerciseProgress]) {
        records = progress.count(where: { $0.recordPoint != nil })
    }
}
