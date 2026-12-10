//
//  SetSeriesStamina.swift
//  vivobody
//
//  Ordered equal-weight working-set runs, with explicit effort ambiguity.
//  Retention and set-to-set steps describe logged reps; they never diagnose
//  fatigue or recovery.
//  Same-load trends match exercise, resistance semantics, bodyweight when
//  relevant, first reps, first RIR, and run length across the entire archive.
//

import Foundation

nonisolated struct StaminaSeries: Identifiable, Hashable {
    let id: String
    let date: Date
    let historyKey: String
    let name: String
    let pattern: MovementPattern?
    let loadProfile: ExerciseLoadProfile
    let bodyweight: Double
    let weight: Double
    let reps: [Int]
    let rir: [Int?]
    let heldBackIndices: Set<Int>

    var retention: Double {
        Double(reps.last ?? 0) / Double(reps.first ?? 1)
    }

    var isHeldBack: Bool {
        !heldBackIndices.isEmpty
    }

    var hasUnratedSets: Bool {
        rir.contains(nil)
    }

    struct ComparisonKey: Hashable {
        let historyKey: String
        let loadProfile: ExerciseLoadProfile
        let weight: Double
        let bodyweight: Double
        let count: Int
        let firstReps: Int
        let firstRIR: Int?
        let fullyRated: Bool
    }

    var comparisonKey: ComparisonKey? {
        guard !isHeldBack, loadProfile.mode != .nonComparable else { return nil }
        let usesBodyweight = loadProfile.mode == .bodyweightAdded || loadProfile.mode == .assistanceSubtracted
        guard !usesBodyweight || bodyweight > 0 else { return nil }
        return ComparisonKey(
            historyKey: historyKey, loadProfile: loadProfile,
            weight: weight, bodyweight: usesBodyweight ? bodyweight : 0,
            count: reps.count, firstReps: reps.first ?? 0,
            firstRIR: rir.first ?? nil, fullyRated: !hasUnratedSets
        )
    }
}

nonisolated struct ExerciseStamina: Hashable {
    let series: [StaminaSeries]
    let includedSeries: [StaminaSeries]
    let steps: RepSteps
    let typicalSets: [TypicalSet]
    let maximumIncludedRetention: Double
    let trend: [StaminaSeries]

    init(series: [StaminaSeries]) {
        let sorted = series.enumerated().sorted {
            $0.element.date == $1.element.date
                ? $0.offset < $1.offset
                : $0.element.date < $1.element.date
        }.map(\.element)
        let included = sorted.filter { !$0.isHeldBack }
        let latestKey = sorted.last?.comparisonKey

        self.series = sorted
        includedSeries = included
        steps = RepSteps(series: included)
        typicalSets = TypicalSet.profile(included)
        maximumIncludedRetention = included.map(\.retention).max() ?? 1
        trend = latestKey.map { key in
            sorted.filter { $0.comparisonKey == key }
        } ?? []
    }

    var latest: StaminaSeries? {
        series.last
    }

    /// Closest chart point to a scrubbed date. The included series are
    /// chronological, so selection is logarithmic rather than a full scan on
    /// every gesture update.
    func nearestIncludedSeries(to date: Date) -> StaminaSeries? {
        guard !includedSeries.isEmpty else { return nil }
        var lower = includedSeries.startIndex
        var upper = includedSeries.endIndex
        while lower < upper {
            let middle = lower + (upper - lower) / 2
            if includedSeries[middle].date < date {
                lower = middle + 1
            } else {
                upper = middle
            }
        }
        if lower == includedSeries.startIndex {
            return includedSeries[lower]
        }
        if lower == includedSeries.endIndex {
            return includedSeries[lower - 1]
        }
        let before = includedSeries[lower - 1]
        let after = includedSeries[lower]
        return date.timeIntervalSince(before.date) <= after.date.timeIntervalSince(date)
            ? before
            : after
    }
}

nonisolated struct RepSteps: Hashable {
    enum Kind: CaseIterable {
        case fewer, same, more
    }

    private(set) var fewer = 0
    private(set) var same = 0
    private(set) var more = 0

    init(series: [StaminaSeries]) {
        for run in series {
            for (previous, next) in zip(run.reps, run.reps.dropFirst()) {
                if next < previous {
                    fewer += 1
                } else if next > previous {
                    more += 1
                } else {
                    same += 1
                }
            }
        }
    }

    var total: Int {
        fewer + same + more
    }

    func count(_ kind: Kind) -> Int {
        switch kind {
        case .fewer: fewer
        case .same: same
        case .more: more
        }
    }

    /// Whole percentages that always add up to 100, using largest remainders.
    var percentages: [Kind: Int] {
        guard total > 0 else { return [:] }
        let exact = Kind.allCases.map { (kind: $0, value: Double(count($0)) * 100 / Double(total)) }
        var result = Dictionary(uniqueKeysWithValues: exact.map { ($0.kind, Int($0.value)) })
        let missing = 100 - result.values.reduce(0, +)
        let byRemainder = exact.sorted { $0.value.truncatingRemainder(dividingBy: 1) > $1.value.truncatingRemainder(dividingBy: 1) }
        for item in byRemainder.prefix(missing) {
            result[item.kind, default: 0] += 1
        }
        return result
    }
}

nonisolated struct TypicalSet: Identifiable, Hashable {
    let number: Int
    let reps: Double
    let seriesCount: Int
    var id: Int {
        number
    }

    /// Starts at the mean first set, then adds the mean change at each step
    /// from the series that reached it. Averaging raw reps per position would
    /// let longer series with higher rep targets lift later sets.
    static func profile(_ series: [StaminaSeries], limit: Int = 6) -> [TypicalSet] {
        guard !series.isEmpty else { return [] }
        let firstReps = series.map { Double($0.reps.first ?? 0) }
        var result = [TypicalSet(number: 1, reps: firstReps.reduce(0, +) / Double(series.count), seriesCount: series.count)]
        for index in 1 ..< limit {
            let reached = series.filter { $0.reps.count > index }
            guard !reached.isEmpty else { break }
            let change = reached.reduce(0.0) { $0 + Double($1.reps[index] - $1.reps[index - 1]) } / Double(reached.count)
            result.append(TypicalSet(number: index + 1, reps: max(0, result[index - 1].reps + change), seriesCount: reached.count))
        }
        return result
    }
}

nonisolated struct SetSeriesStamina {
    struct Pattern: Identifiable {
        let pattern: MovementPattern
        let series: [StaminaSeries]
        let retention: Double
        let steps: RepSteps
        let typicalSets: [TypicalSet]
        let change: Double?
        let matchedComparisons: Int
        var id: MovementPattern {
            pattern
        }
    }

    let series: [StaminaSeries]
    let patterns: [Pattern]
    let heldBackCount: Int
    let unratedCount: Int
    let unclassifiedCount: Int

    var byExercise: [String: ExerciseStamina] {
        Dictionary(grouping: series, by: \.historyKey).mapValues { ExerciseStamina(series: $0) }
    }

    static func make(series: [StaminaSeries], now: Date) -> SetSeriesStamina {
        let history = series.filter { $0.date <= now }
        let included = history.filter { !$0.isHeldBack }
        let patterns = MovementPattern.allCases.compactMap { pattern -> Pattern? in
            let values = included.filter { $0.pattern == pattern }
            guard !values.isEmpty else { return nil }
            let comparison = matchedChange(series.filter { $0.pattern == pattern }, now: now)
            return Pattern(
                pattern: pattern, series: values,
                retention: mean(values.map(\.retention)),
                steps: RepSteps(series: values), typicalSets: TypicalSet.profile(values),
                change: comparison.change,
                matchedComparisons: comparison.count
            )
        }
        return SetSeriesStamina(
            series: history, patterns: patterns,
            heldBackCount: history.count(where: \.isHeldBack),
            unratedCount: included.count(where: \.hasUnratedSets),
            unclassifiedCount: included.count { $0.pattern == nil }
        )
    }

    /// First-to-latest recorded dates at exactly matched prescriptions.
    /// Multiple runs on either endpoint date contribute their mean retention.
    /// Unmatched changes in the mix of exercises cannot create a trend.
    static func matchedChange(_ series: [StaminaSeries], now: Date) -> (change: Double?, count: Int) {
        var matched: [StaminaSeries.ComparisonKey: [StaminaSeries]] = [:]
        for run in series where run.date <= now {
            guard let key = run.comparisonKey else { continue }
            matched[key, default: []].append(run)
        }
        let differences = matched.values.compactMap { runs -> Double? in
            guard let first = runs.map(\.date).min(), let last = runs.map(\.date).max(),
                  first < last else { return nil }
            let baseline = runs.filter { $0.date == first }.map(\.retention)
            let latest = runs.filter { $0.date == last }.map(\.retention)
            return mean(latest) - mean(baseline)
        }
        return (differences.isEmpty ? nil : mean(differences), differences.count)
    }

    private static func mean(_ values: [Double]) -> Double {
        values.reduce(0, +) / Double(max(1, values.count))
    }
}

nonisolated extension AnalyticsAccumulator {
    func staminaSeries(now: Date, isCancelled: @Sendable () -> Bool = { false }) -> [StaminaSeries] {
        var result: [StaminaSeries] = []
        for session in sessions where session.isCompleted && session.date <= now {
            guard !isCancelled() else { break }
            for (index, replay) in session.exercises.enumerated() {
                result += StaminaRunBuilder.runs(
                    exercise: replay.exercise, date: session.date,
                    identity: "\(session.session.id):\(index)"
                )
            }
        }
        return result.enumerated().sorted {
            $0.element.date == $1.element.date ? $0.offset < $1.offset : $0.element.date < $1.element.date
        }.map(\.element)
    }
}

private nonisolated enum StaminaRunBuilder {
    static func runs(exercise: AnalyticsExerciseSnapshot, date: Date, identity: String) -> [StaminaSeries] {
        guard exercise.modality == .dynamicStrength, exercise.trackingMode == .reps else { return [] }
        var runs: [StaminaSeries] = []
        var pending: [AnalyticsSetSnapshot] = []
        var start = 0
        for (index, set) in exercise.sets.enumerated() {
            let valid = set.isCompleted && set.reps > 0 && set.weight.isFinite && set.weight >= 0
            if !valid || pending.first.map({ $0.weight != set.weight }) == true {
                append(pending, exercise: exercise, date: date, id: "\(identity):\(start)", to: &runs)
                pending = []
            }
            if valid {
                if pending.isEmpty {
                    start = index
                }
                pending.append(set)
            }
        }
        append(pending, exercise: exercise, date: date, id: "\(identity):\(start)", to: &runs)
        return runs
    }

    private static func append(
        _ sets: [AnalyticsSetSnapshot], exercise: AnalyticsExerciseSnapshot,
        date: Date, id: String, to runs: inout [StaminaSeries]
    ) {
        guard sets.count >= 3, let first = sets.first else { return }
        let rir = sets.map { $0.rirLogged ? $0.repsInReserve : nil }
        var minimumRIR: Int?
        var heldBack: Set<Int> = []
        for (index, rating) in rir.enumerated() {
            guard let rating else { continue }
            if let earlier = minimumRIR, rating > earlier {
                heldBack.insert(index)
            }
            minimumRIR = min(minimumRIR ?? rating, rating)
        }
        runs.append(StaminaSeries(
            id: id, date: date, historyKey: exercise.historyKey, name: exercise.name,
            pattern: exercise.classification?.pattern, loadProfile: exercise.loadProfile,
            bodyweight: exercise.bodyweightAtSession, weight: first.weight,
            reps: sets.map(\.reps), rir: rir, heldBackIndices: heldBack
        ))
    }
}
