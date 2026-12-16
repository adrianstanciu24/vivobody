//
//  ExerciseDetailReadModelTrainingReports.swift
//  vivobody
//
//  Pure Exercise Detail projections for actionable training reports:
//  effort, progression cadence, weekly volume, and their complete
//  accessibility-ready text.
//

import Foundation
import VivoKit

extension ExerciseDetailReadModel {
    @MainActor
    static func weeklyVolume(
        contribution: ExerciseVolumeContribution?,
        stats: [MuscleVolumeStat]
    ) -> WeeklyVolume? {
        weeklyVolume(
            contribution: contribution,
            statsByMuscle: Dictionary(
                uniqueKeysWithValues: stats.map { ($0.muscle, $0) }
            )
        )
    }

    @MainActor
    static func effort(
        _ summary: ExerciseEffortSummary?,
        exercise: ExerciseDescriptor
    ) -> Effort? {
        guard exercise.supportsEstimatedOneRepMax, let summary else {
            return nil
        }
        let average = oneDecimal(summary.avgRIR)
        let setNoun = summary.lastSessionSetCount == 1 ? "set" : "sets"
        let last = "Last rated workout · \(summary.lastSessionSetCount) \(setNoun)"
        return Effort(
            averageRIR: summary.avgRIR,
            averageText: average,
            lastSessionSetCount: summary.lastSessionSetCount,
            lastSessionText: last,
            lifetimeLoggedSetCount: summary.loggedSetCount,
            verdict: summary.verdict,
            accessibilityLabel: "Effort. Average RIR \(oneDecimal(summary.avgRIR)) across \(summary.lastSessionSetCount) \(setNoun) in the last rated workout. Based on \(summary.loggedSetCount) logged RIR readings."
        )
    }

    @MainActor
    static func cadence(
        _ cadence: ProgressionCadence?,
        unit: WeightUnit
    ) -> Cadence? {
        guard let cadence else { return nil }
        let eventCount = cadence.increases.count + 1
        let recentEvents: [ProgressionCadence.Event] = if cadence.increases.count >= cadenceEventLimit {
            Array(cadence.increases.suffix(cadenceEventLimit))
        } else {
            [cadence.baseline] + cadence.increases
        }
        let visible = recentEvents.map {
            LoadEvent(date: $0.date, load: $0.load)
        }
        let currentGap = dayCountText(
            cadence.daysSinceLastIncrease,
            todayText: "Today"
        )
        let currentDetail: String
        if cadence.daysSinceLastIncrease == 0 {
            currentDetail = "New load best"
        } else if cadence.daysSinceLastIncrease < cadence.medianGapDays {
            currentDetail = "Within your usual interval"
        } else if cadence.daysSinceLastIncrease == cadence.medianGapDays {
            currentDetail = "At your usual interval"
        } else {
            let beyond = cadence.daysSinceLastIncrease - cadence.medianGapDays
            currentDetail = "\(dayCountText(beyond)) longer than usual"
        }
        let count = cadence.increases.count
        let evidenceBase = "Based on \(count) \(count == 1 ? "increase" : "increases")"
        let evidence = cadence.isEarlyRead
            ? "\(evidenceBase) · early read"
            : evidenceBase
        let first = WeightFormatter.string(
            visible.first?.load ?? cadence.baseline.load,
            unit: unit,
            includeUnit: false
        )
        let last = WeightFormatter.string(
            visible.last?.load ?? cadence.baseline.load,
            unit: unit,
            includeUnit: false
        )
        let currentSentence = cadence.daysSinceLastIncrease == 0
            ? "The latest increase was today"
            : "It has been \(dayCountText(cadence.daysSinceLastIncrease)) since the last increase"
        let rangeContext = eventCount > cadenceEventLimit
            ? "Recent visible load bests"
            : "Visible load bests"
        let firstAccessible = WeightFormatter.string(
            visible.first?.load ?? cadence.baseline.load,
            unit: unit
        )
        let lastAccessible = WeightFormatter.string(
            visible.last?.load ?? cadence.baseline.load,
            unit: unit
        )
        return Cadence(
            visibleEvents: visible,
            showsRecentSubset: eventCount > cadenceEventLimit,
            medianGapDays: cadence.medianGapDays,
            daysSinceLastIncrease: cadence.daysSinceLastIncrease,
            isPastUsualRhythm: cadence.isPastUsualRhythm,
            isEarlyRead: cadence.isEarlyRead,
            usualPaceText: "~\(cadence.medianGapDays)",
            currentGapText: currentGap,
            currentDetailText: currentDetail,
            evidenceText: evidence,
            loadRangeText: "\(first) → \(last) \(unit.symbol)",
            accessibilityLabel: "Load cadence. New load bests are about \(dayCountText(cadence.medianGapDays)) apart. \(currentSentence), \(currentDetail.lowercased()). \(evidence.replacingOccurrences(of: " · ", with: ", ")). \(rangeContext) run from \(firstAccessible) to \(lastAccessible)."
        )
    }

    @MainActor
    static func weeklyVolume(
        contribution: ExerciseVolumeContribution?,
        statsByMuscle: [Muscle: MuscleVolumeStat]
    ) -> WeeklyVolume? {
        guard let contribution else { return nil }
        let rows = contribution.shares.prefix(weeklyVolumeRowLimit).map { share in
            let stat = statsByMuscle[share.muscle]
            let total = max(stat?.effectiveSets ?? share.sets, share.sets)
            let role = share.role.map { ", \($0.displayName.lowercased())" } ?? ""
            let accessibility = "\(share.muscle.displayName)\(role). \(setsLabel(share.sets)) weighted sets from this exercise in the last 7 days. \(setsLabel(total)) weighted sets across all exercises. Orange shows this exercise; gray shows other exercises."
            return WeeklyVolumeRow(
                muscle: share.muscle,
                role: share.role,
                contributionSets: share.sets,
                totalSets: total,
                contributionText: setsLabel(share.sets),
                totalText: setsLabel(total),
                accessibilityLabel: accessibility
            )
        }
        guard !rows.isEmpty else { return nil }
        return WeeklyVolume(
            rows: rows,
            caption: "Orange: this exercise. Gray: other exercises. Weighted sets account for effort and muscle role."
        )
    }

    static func setsLabel(_ value: Double) -> String {
        value <= 0 ? "0" : oneDecimal(value)
    }

    static func oneDecimal(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(1)))
    }

    static func dayCountText(
        _ days: Int,
        todayText: String? = nil
    ) -> String {
        if days == 0, let todayText {
            return todayText
        }
        return "\(days) \(days == 1 ? "day" : "days")"
    }
}
