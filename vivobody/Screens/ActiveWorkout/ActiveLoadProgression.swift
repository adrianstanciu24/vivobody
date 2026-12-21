//
//  ActiveLoadProgression.swift
//  vivobody
//
//  An earned load change is optional and applies only to an untouched
//  exercise in today's draft, never to the saved routine or history.
//

import SwiftUI
import VivoKit

extension ActiveExerciseCard {
    var progressionButton: ActiveProgressionButton? {
        guard let suggestion = suggestedLoad else { return nil }
        return ActiveProgressionButton(
            load: suggestion,
            unit: unit,
            mode: exercise.loadMode,
            count: sets.count
        ) {
            // A completion or a synced edit can arrive while the prompt is open.
            guard suggestedLoad == suggestion else { return }
            exercise.plannedWeight = suggestion
            for set in sets {
                set.plannedWeight = suggestion
                set.weight = suggestion
            }
            saveActiveSessionChanges()
            Haptics.selection()
        }
    }

    private var suggestedLoad: Double? {
        guard isActive, !isEditingArchive, acceptsValueInput,
              exercise.tracksRIR, exercise.tracksResistance, exercise.loadMode.supportsLoadComparison,
              let previousInstance, previousInstance.metProgressionGoal,
              let target = previousInstance.nextTargets.first else { return nil }
        let pending = sets
        guard pending.count == previousInstance.nextTargets.count,
              pending.allSatisfy({
                  !$0.isCompleted && $0.weight == target.weight && $0.plannedWeight == target.weight
                      && $0.reps == target.reps && $0.plannedReps == target.reps
              }) else { return nil }
        let current = WeightFormatter.toDisplay(target.weight, unit: unit)
        guard unit.strengthRange.contains(current), current > 0 || exercise.loadMode == .bodyweightAdded else { return nil }
        let step = exercise.loadMode == .assistanceSubtracted ? -weightStep : weightStep
        let next = ((current + step) * 100).rounded() / 100
        guard unit.strengthRange.contains(next) else { return nil }
        return WeightFormatter.toCanonical(next, unit: unit)
    }
}

struct ActiveProgressionButton: View {
    let load: Double
    let unit: WeightUnit
    let mode: ExerciseLoadMode
    let count: Int
    let apply: () -> Void

    @State private var confirming = false

    private var label: String {
        let display = WeightFormatter.toDisplay(load, unit: unit)
        let value = display.formatted(.number.precision(.fractionLength(0 ... 2)))
        return "\(value) \(unit.symbol)"
    }

    private var proposedLoad: String {
        switch mode {
        case .assistanceSubtracted: load == 0 ? "unassisted" : "\(label) assistance"
        case .bodyweightAdded: "BW + \(label)"
        default: label
        }
    }

    var body: some View {
        Button {
            confirming = true
        } label: {
            Label("Try \(label)", systemImage: mode == .assistanceSubtracted ? "arrow.down" : "arrow.up")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Tint.primaryText)
                .padding(.horizontal, Space.md)
                .padding(.vertical, Space.sm)
                .background(Tint.primaryText.opacity(0.12), in: Capsule())
                .frame(minHeight: Space.tapMin)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("workoutProgressionSuggestion")
        .accessibilityLabel("Try \(proposedLoad)")
        .accessibilityHint("Review a suggested change for today's sets")
        .alert("Try \(proposedLoad) for all \(count) sets?", isPresented: $confirming) {
            Button("Apply to today's sets", action: apply)
            Button("Keep current load", role: .cancel) {}
        } message: {
            Text("You hit every rep target last time. Your logged ratings averaged at least 2 reps in reserve. Only today's load changes, not your reps or saved routine.")
        }
    }
}
