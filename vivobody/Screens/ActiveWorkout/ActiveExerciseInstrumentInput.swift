//
//  ActiveExerciseInstrumentInput.swift
//  vivobody
//
//  Immutable, model-free presentation input for one active exercise card.
//  The assembler owns phase, set-status, resistance, modality, and primary-
//  action decisions so focused SwiftUI leaves do not reach into a session.
//

import Foundation
import VivoKit

nonisolated struct ActiveExerciseSetSnapshot: Equatable {
    let id: UUID
    let weight: Double
    let reps: Int
    let duration: TimeInterval
    let isCompleted: Bool
    /// The logged effort rating; nil when the set carries none.
    let repsInReserve: Int?
}

nonisolated enum ActiveSetIndicatorStatus: Equatable {
    case completed
    case current
    case pending
}

nonisolated struct ActiveSetIndicatorInput: Equatable, Identifiable {
    let id: UUID
    let number: Int
    let status: ActiveSetIndicatorStatus
    let completedValue: String?
    let canRemove: Bool

    var accessibilityValue: String {
        switch status {
        case .completed:
            "Completed, \(completedValue ?? "")"
        case .current:
            "Current"
        case .pending:
            "Pending"
        }
    }
}

nonisolated struct ActiveExerciseIdentityInput: Equatable {
    let name: String
    let supersetTag: String?
    let sets: [ActiveSetIndicatorInput]
}

nonisolated struct ActiveStepIncrementInput: Equatable {
    enum Kind: Equatable {
        case weight(WeightUnit)
        case duration
    }

    let kind: Kind
    let selected: Double
    let options: [Double]

    var label: String {
        label(for: selected)
    }

    func label(for option: Double) -> String {
        switch kind {
        case let .weight(unit):
            option.formatted(
                .number.precision(.fractionLength(0 ... 2))
            ) + " \(unit.symbol)"
        case .duration:
            DurationFormatter.stepLabel(option)
        }
    }

    var accessibilityLabel: String {
        switch kind {
        case .weight: "Weight increment"
        case .duration: "Time increment"
        }
    }

    var accessibilityValue: String {
        switch kind {
        case .weight:
            return label
        case .duration:
            let seconds = Int(selected.rounded())
            return seconds == 1 ? "1 second" : "\(seconds) seconds"
        }
    }

    func next() -> Double {
        let index = options.firstIndex(of: selected) ?? 0
        return options[(index + 1) % options.count]
    }
}

nonisolated struct ActiveExerciseConfigurationInput: Equatable {
    let setCount: Int
    let removableSetID: UUID?
    let stepIncrement: ActiveStepIncrementInput?

    var setLegend: String {
        setCount == 1 ? "SET" : "SETS"
    }
}

nonisolated enum ActiveResistanceInstrumentStyle: Equatable {
    case unloaded
    case bodyweightAdded
    case enteredLoad
}

nonisolated struct ActiveExerciseInstrumentInput: Equatable {
    let modality: ExerciseModality
    let loadMode: ExerciseLoadMode
    let tracksResistance: Bool
    let unit: WeightUnit
    let weightStep: Double
    let durationStep: Double
    let isActivePage: Bool
    let scrubCancellationID: Int

    var resistanceStyle: ActiveResistanceInstrumentStyle {
        if !tracksResistance {
            return .unloaded
        }
        return loadMode == .bodyweightAdded ? .bodyweightAdded : .enteredLoad
    }

    var loadInputLabel: String {
        loadMode.inputLabel
    }

    var showsAssistanceDirection: Bool {
        loadMode == .assistanceSubtracted
    }

    func loadUnit(for displayedWeight: Double) -> String {
        if loadMode == .nonComparable, displayedWeight <= 0 {
            return ""
        }
        return unit.symbol
    }

    func loadText(for displayedWeight: Double) -> String? {
        guard loadMode == .nonComparable else { return nil }
        guard displayedWeight > 0 else { return "Not set" }
        return displayedWeight.formatted(
            .number.precision(.fractionLength(0 ... 2))
        )
    }

    func resistanceAccessibilityValue(for displayedWeight: Double) -> String {
        let number = loadText(for: displayedWeight) ?? ""
        let unit = loadUnit(for: displayedWeight)
        return number + (unit.isEmpty ? "" : " \(unit)")
    }
}

nonisolated struct ActiveRepsInstrumentInput: Equatable {
    let instrument: ActiveExerciseInstrumentInput
}

nonisolated struct ActiveDurationInstrumentInput: Equatable {
    let instrument: ActiveExerciseInstrumentInput
}

nonisolated enum ActiveExerciseMetricInput: Equatable {
    case empty
    case reps(ActiveRepsInstrumentInput)
    case duration(ActiveDurationInstrumentInput)
    case ledger(ActiveSetLedgerInput)
}

/// One logged set on a finished exercise's page.
nonisolated struct ActiveSetLedgerRowInput: Equatable, Identifiable {
    let id: UUID
    let number: Int
    /// The set's work: "135 lb × 8", "BW × 8", "12 reps", or "0:45".
    let value: String
    /// What qualifies the work: effort for reps, load for a timed set.
    let detail: String?
    let accessibilityValue: String
}

/// Every set of an exercise that has no set left to do.
nonisolated struct ActiveSetLedgerInput: Equatable {
    /// "3 sets · 22 reps" or "3 sets · 2:15 total".
    let summary: String
    let rows: [ActiveSetLedgerRowInput]
}

nonisolated struct ActiveExercisePageStatus: Equatable {
    let name: String
    let isFinished: Bool
}

/// Where a finished exercise's page sends the user next.
nonisolated enum ActiveExerciseContinuation: Equatable {
    case exercise(pageIndex: Int, name: String)
    case summary(pageIndex: Int)

    /// The nearest unfinished exercise after this page, then the nearest
    /// before it. With none left, the summary page that follows the last
    /// exercise.
    static func after(
        pageIndex: Int,
        pages: [ActiveExercisePageStatus]
    ) -> ActiveExerciseContinuation {
        let later = pages.indices.filter { $0 > pageIndex }
        let earlier = pages.indices.filter { $0 < pageIndex }
        guard let next = (later + earlier).first(where: { !pages[$0].isFinished }) else {
            return .summary(pageIndex: pages.count)
        }
        return .exercise(pageIndex: next, name: pages[next].name)
    }

    var pageIndex: Int {
        switch self {
        case let .exercise(pageIndex, _), let .summary(pageIndex): pageIndex
        }
    }

    var title: String {
        switch self {
        case .exercise: "Continue"
        case .summary: "View summary"
        }
    }

    var caption: String {
        switch self {
        case let .exercise(_, name): "Next: \(name)"
        case .summary: "All sets logged"
        }
    }
}

nonisolated struct ActiveSetCompletionButtonInput: Equatable {
    let setID: UUID
    let reps: Int
    let weight: Double
    let loadMode: ExerciseLoadMode
    let isPending: Bool
    let isLastSet: Bool
    let title: String
    let accessibilityLabelOverride: String?
}

nonisolated enum ActiveExercisePrimaryActionInput: Equatable {
    case addFirstSet
    case complete(ActiveSetCompletionButtonInput)
    case proceed(ActiveExerciseContinuation)
}

nonisolated struct ActiveExerciseEffortActionInput: Equatable {
    let showsRIRControl: Bool
    let primaryAction: ActiveExercisePrimaryActionInput
}

nonisolated struct ActiveExerciseCardInput: Equatable {
    let identity: ActiveExerciseIdentityInput
    let configuration: ActiveExerciseConfigurationInput
    let metric: ActiveExerciseMetricInput
    let effortAction: ActiveExerciseEffortActionInput

    /// Non-nil when every set is logged, so the page lists them instead of
    /// showing the working-set instrument.
    var ledger: ActiveSetLedgerInput? {
        if case let .ledger(ledger) = metric {
            return ledger
        }
        return nil
    }
}

nonisolated struct ActiveExerciseCardSource: Equatable {
    let name: String
    let supersetTag: String?
    let trackingMode: TrackingMode
    let modality: ExerciseModality
    let loadMode: ExerciseLoadMode
    let tracksResistance: Bool
    let unit: WeightUnit
    let weightStep: Double
    let durationStep: Double
    let isActivePage: Bool
    let scrubCancellationID: Int
    let orderedSets: [ActiveExerciseSetSnapshot]
    let activeSetID: UUID?
    let pendingCompletionSetID: UUID?
    let continuation: ActiveExerciseContinuation

    func makeInput() -> ActiveExerciseCardInput {
        let activeIndex = activeSetID.flatMap { id in
            orderedSets.firstIndex(where: { $0.id == id })
        }
        let activeSet = activeIndex.map { orderedSets[$0] }
        let indicators = orderedSets.enumerated().map { index, set in
            ActiveSetIndicatorInput(
                id: set.id,
                number: index + 1,
                status: set.isCompleted
                    ? .completed
                    : (set.id == activeSetID ? .current : .pending),
                completedValue: set.isCompleted ? setLabel(for: set) : nil,
                canRemove: !set.isCompleted && orderedSets.count > 1
            )
        }
        let removableSetID = orderedSets.count > 1
            ? orderedSets.last(where: { !$0.isCompleted })?.id
            : nil
        let instrument = ActiveExerciseInstrumentInput(
            modality: modality,
            loadMode: loadMode,
            tracksResistance: tracksResistance,
            unit: unit,
            weightStep: weightStep,
            durationStep: durationStep,
            isActivePage: isActivePage,
            scrubCancellationID: scrubCancellationID
        )
        let configuration = ActiveExerciseConfigurationInput(
            setCount: orderedSets.count,
            removableSetID: removableSetID,
            stepIncrement: activeSet == nil ? nil : makeStepIncrement()
        )
        let metric = makeMetricInput(instrument: instrument, activeSet: activeSet)
        let action = makePrimaryAction(activeSet: activeSet, activeIndex: activeIndex)
        return ActiveExerciseCardInput(
            identity: ActiveExerciseIdentityInput(
                name: name,
                supersetTag: supersetTag,
                sets: indicators
            ),
            configuration: configuration,
            metric: metric,
            effortAction: ActiveExerciseEffortActionInput(
                showsRIRControl: activeSet != nil
                    && trackingMode == .reps
                    && modality == .dynamicStrength,
                primaryAction: action
            )
        )
    }

    private func makeStepIncrement() -> ActiveStepIncrementInput? {
        switch trackingMode {
        case .reps:
            guard tracksResistance else { return nil }
            return ActiveStepIncrementInput(
                kind: .weight(unit),
                selected: weightStep,
                options: unit.strengthStepOptions
            )
        case .duration:
            return ActiveStepIncrementInput(
                kind: .duration,
                selected: durationStep,
                options: DurationFormatter.stepOptions
            )
        }
    }

    private func makeMetricInput(
        instrument: ActiveExerciseInstrumentInput,
        activeSet: ActiveExerciseSetSnapshot?
    ) -> ActiveExerciseMetricInput {
        guard !orderedSets.isEmpty else { return .empty }
        guard activeSet != nil else { return .ledger(makeLedger()) }
        switch trackingMode {
        case .reps:
            return .reps(ActiveRepsInstrumentInput(instrument: instrument))
        case .duration:
            return .duration(ActiveDurationInstrumentInput(instrument: instrument))
        }
    }

    private func makeLedger() -> ActiveSetLedgerInput {
        let count = CountLabel.string(orderedSets.count, "set")
        let total: String
        switch trackingMode {
        case .reps:
            total = CountLabel.string(orderedSets.reduce(0) { $0 + $1.reps }, "rep")
        case .duration:
            let seconds = orderedSets.reduce(0) { $0 + $1.duration }
            total = "\(DurationFormatter.string(seconds)) total"
        }
        return ActiveSetLedgerInput(
            summary: "\(count) · \(total)",
            rows: orderedSets.enumerated().map { index, set in
                switch trackingMode {
                case .reps: repsLedgerRow(set, number: index + 1)
                case .duration: durationLedgerRow(set, number: index + 1)
                }
            }
        )
    }

    private func repsLedgerRow(
        _ set: ActiveExerciseSetSnapshot,
        number: Int
    ) -> ActiveSetLedgerRowInput {
        let load = loadMode.loggedLoadLabel(set.weight, unit: unit, includeUnit: true)
        let spokenWork = loadMode.completionAccessibilityLabel(
            reps: set.reps,
            loggedWeight: set.weight,
            unit: unit
        )
        let spokenEffort = set.repsInReserve.map {
            let reps = $0 == 1 ? "rep" : "reps"
            return ", \(RIRSelector.displayLabel($0)) \(reps) left in the tank"
        }
        return ActiveSetLedgerRowInput(
            id: set.id,
            number: number,
            value: load.map { "\($0) × \(set.reps)" } ?? CountLabel.string(set.reps, "rep"),
            detail: set.repsInReserve.map { "RIR \(RIRSelector.displayLabel($0))" },
            accessibilityValue: spokenWork + (spokenEffort ?? "")
        )
    }

    private func durationLedgerRow(
        _ set: ActiveExerciseSetSnapshot,
        number: Int
    ) -> ActiveSetLedgerRowInput {
        let time = DurationFormatter.string(set.duration)
        let spokenLoad = loadMode.accessibilityLoadDescription(set.weight, unit: unit)
        return ActiveSetLedgerRowInput(
            id: set.id,
            number: number,
            value: time,
            detail: loadMode.summaryLoadLabel(set.weight, unit: unit),
            accessibilityValue: "\(modality.durationLabel) \(time)"
                + (spokenLoad.map { ", \($0)" } ?? "")
        )
    }

    private func makePrimaryAction(
        activeSet: ActiveExerciseSetSnapshot?,
        activeIndex: Int?
    ) -> ActiveExercisePrimaryActionInput {
        guard !orderedSets.isEmpty else { return .addFirstSet }
        guard let activeSet, let activeIndex else { return .proceed(continuation) }
        let isLastSet = activeIndex == orderedSets.count - 1
        let accessibilityLabel: String? = if trackingMode == .duration {
            "\(modality.durationLabel) \(DurationFormatter.string(activeSet.duration))"
                + (loadMode.accessibilityLoadDescription(activeSet.weight, unit: unit)
                    .map { ", \($0)" } ?? "")
        } else {
            nil
        }
        return .complete(
            ActiveSetCompletionButtonInput(
                setID: activeSet.id,
                reps: activeSet.reps,
                weight: activeSet.weight,
                loadMode: loadMode,
                isPending: pendingCompletionSetID == activeSet.id,
                isLastSet: isLastSet,
                title: completionTitle(isLastSet: isLastSet),
                accessibilityLabelOverride: accessibilityLabel
            )
        )
    }

    private func completionTitle(isLastSet: Bool) -> String {
        if trackingMode == .duration {
            let verb = isLastSet ? "Finish" : "Complete"
            return "\(verb) \(modality.durationLabelLowercased)"
        }
        return isLastSet ? "Finish exercise" : "Complete set"
    }

    private func setLabel(for set: ActiveExerciseSetSnapshot) -> String {
        SetSpecFormatter.format(
            weight: set.weight,
            reps: set.reps,
            duration: set.duration,
            trackingMode: trackingMode,
            loadMode: loadMode,
            unit: unit
        )
    }
}
