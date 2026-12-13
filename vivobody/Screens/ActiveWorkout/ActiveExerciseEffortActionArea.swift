//
//  ActiveExerciseEffortActionArea.swift
//  vivobody
//
//  Focused RIR and primary-action leaves for the active exercise card.
//  Eligibility and action copy are precomputed; bindings and UUID actions
//  keep mutation ownership with ActiveExerciseCard.
//

import SwiftUI
import VivoKit

struct ActiveExerciseEffortSection: View {
    let input: ActiveExerciseEffortActionInput
    @Binding var rir: Int?

    var body: some View {
        if input.showsRIRControl {
            RIRSelector(value: $rir, instrument: true)
        }
    }
}

struct ActiveExerciseActionArea: View {
    let input: ActiveExerciseEffortActionInput
    let addSet: () -> Void
    let completeSet: (UUID) -> Void
    let continueWorkout: (_ pageIndex: Int) -> Void

    var body: some View {
        switch input.primaryAction {
        case .addFirstSet:
            addFirstSetAction
        case let .complete(button):
            SetCompleteButton(
                reps: button.reps,
                weight: button.weight,
                loadMode: button.loadMode,
                isComplete: button.isPending,
                intensity: button.isLastSet ? .peak : .standard,
                title: button.title,
                accessibilityLabelOverride: button.accessibilityLabelOverride,
                onToggle: { completeSet(button.setID) }
            )
            .accessibilityIdentifier("completeSetButton")
        case let .proceed(continuation):
            // Paging is not a logged action, so it keeps a quiet tick
            // instead of the button's crescendo.
            PrimaryActionButton(
                title: continuation.title,
                subtitle: Text(continuation.caption),
                inputLabels: [continuation.title, "Next"],
                feedback: { Haptics.selection() },
                action: { continueWorkout(continuation.pageIndex) }
            )
            .accessibilityIdentifier("continueWorkoutButton")
        }
    }

    private var addFirstSetAction: some View {
        Button(action: addSet) {
            HStack(spacing: Space.md) {
                Text("Add set")
                Spacer()
                Image(systemName: "plus")
                    .accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity)
        }
        .primaryButtonStyle()
        .accessibilityLabel("Add a set")
        .accessibilityHint("Creates the first set using this exercise's planned values")
        .accessibilityIdentifier("addFirstSetButton")
    }
}

struct ActiveExerciseEmptyInstrument: View {
    var body: some View {
        Text("No sets")
            .font(Typography.display)
            .foregroundStyle(Ink.secondary)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("emptyExerciseState")
    }
}
