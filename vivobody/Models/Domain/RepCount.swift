//
//  RepCount.swift
//  vivobody
//
//  Shared bounds for repetition counts, so logged sets, Edit Set, and
//  template editors scrub and accept typed entry over the same range.
//

import Foundation

nonisolated enum RepCount {
    /// 100 covers high-rep bodyweight, calf, and endurance sets.
    static let range: ClosedRange<Double> = 1 ... 100
}
