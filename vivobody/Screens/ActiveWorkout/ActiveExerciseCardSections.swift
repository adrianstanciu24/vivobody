//
//  ActiveExerciseCardSections.swift
//  vivobody
//
//  Composition-only bridge from ActiveExerciseCard's model adapter to its
//  focused identity, reps, duration, effort, set-ledger, and primary-action
//  leaves, in the phone column or the wide window's two lanes.
//

import SwiftUI
import VivoKit

extension ActiveExerciseCard {
    var nameRow: some View {
        ActiveExerciseNameSection(
            input: cardInput.identity,
            page: $session.activeExerciseIndex,
            usesPageCounter: lanes == nil && !isEditingArchive,
            position: exerciseIndex + 1,
            count: session.orderedExercises.count,
            group: exercise.group.displayName,
            dynamicTypeSize: dynamicTypeSize,
            density: density
        ) {
            exerciseMenu
        }
    }

    var setPips: some View {
        ActiveSetStatusSection(
            compact: lanes == nil,
            settings: configurationSection,
            input: cardInput.identity,
            actions: ActiveSetIndicatorActions(
                tapCompleted: { id in
                    guard let set = workoutSet(id: id) else { return }
                    Haptics.selection()
                    editingSet = set
                },
                edit: { id in
                    editingSet = workoutSet(id: id)
                },
                markNotDone: { id in
                    guard let set = workoutSet(id: id) else { return }
                    markSetNotDone(set)
                },
                delete: { id in
                    deletingSet = workoutSet(id: id)
                },
                remove: { id in
                    guard let set = workoutSet(id: id) else { return }
                    removeSet(set)
                }
            )
        )
    }

    private var ledgerActions: ActiveSetLedgerActions {
        ActiveSetLedgerActions(
            edit: { id in
                guard let set = workoutSet(id: id) else { return }
                Haptics.selection()
                editingSet = set
            },
            markNotDone: { id in
                guard let set = workoutSet(id: id) else { return }
                markSetNotDone(set)
            },
            delete: { id in
                deletingSet = workoutSet(id: id)
            },
            addSet: addSet
        )
    }

    /// `scrolls` is false where the page itself already scrolls.
    func ledgerList(_ ledger: ActiveSetLedgerInput, scrolls: Bool) -> some View {
        ActiveSetLedgerList(input: ledger, actions: ledgerActions, scrolls: scrolls)
            .frame(maxWidth: .infinity, maxHeight: scrolls ? .infinity : nil, alignment: .top)
            .powerOn(2, animated: isActive)
    }

    /// A finished exercise's page: every logged set in place of the set
    /// timeline, the configuration, and the working values.
    func ledgerArea(_ ledger: ActiveSetLedgerInput, scrolls: Bool) -> some View {
        VStack(alignment: .leading, spacing: Space.md) {
            ActiveSetLedgerSummary(input: ledger)
                .powerOn(1, animated: isActive)
            ledgerList(ledger, scrolls: scrolls)
        }
        .padding(.top, Space.sm)
    }

    var configurationSection: ActiveExerciseConfigurationSection {
        ActiveExerciseConfigurationSection(
            input: cardInput.configuration,
            actions: ActiveExerciseConfigurationActions(
                addSet: addSet,
                removeSet: { id in
                    guard let set = workoutSet(id: id) else { return }
                    removeSet(set)
                },
                selectStep: { step in
                    Haptics.selection()
                    switch exercise.trackingMode {
                    case .reps: setWeightStep(step)
                    case .duration: setDurationStep(step)
                    }
                }
            )
        )
    }

    var metricInstrument: some View {
        VStack(alignment: .leading, spacing: Space.sm) {
            workingValues
            if !isEditingArchive, let index = activeIndex {
                setComparison(index: index, set: sets[index])
            }
        }
    }

    private func setComparison(index: Int, set: WorkoutSet) -> some View {
        func label(_ weight: Double, _ reps: Int, _ duration: TimeInterval) -> String {
            SetSpecFormatter.format(
                weight: exercise.trackedWeight(weight), reps: reps, duration: duration,
                trackingMode: exercise.trackingMode, loadMode: exercise.loadMode,
                unit: unit, includeUnit: true
            )
        }
        let previousSets = previousInstance?.completedSetPrescription ?? []
        let previous = previousSets.indices.contains(index) ? previousSets[index] : nil
        let target = label(set.plannedWeight, set.plannedReps, set.plannedDuration)
        let hasPlan = exercise.trackingMode == .reps ? set.plannedReps > 0 : set.plannedDuration > 0
        let changed = hasPlan && target != label(set.weight, set.reps, set.duration)
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Space.xs))
            : AnyLayout(HStackLayout(spacing: Space.md))
        return layout {
            if let previous {
                Text("Previous: \(label(previous.weight, previous.reps, previous.duration))")
                    .foregroundStyle(Ink.secondary)
            }
            if hasPlan {
                // Reserve the line so the scrubber never moves under a finger.
                Text("Target: \(target)")
                    .foregroundStyle(Ink.primary)
                    .opacity(changed ? 1 : 0)
                    .accessibilityHidden(!changed)
            }
        }
        .font(Typography.caption)
        .monospacedDigit()
        .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder
    private var workingValues: some View {
        let stepMenu = lanes == nil ? configurationSection.stepMenu : nil
        switch cardInput.metric {
        case .empty:
            ActiveExerciseEmptyInstrument()
        case .ledger:
            // A finished exercise shows `ledgerArea` in place of this block.
            EmptyView()
        case let .reps(input):
            ActiveRepsInstrument(
                input: input,
                stepMenu: stepMenu,
                progression: progressionButton,
                weight: weightDisplayBinding,
                reps: repsBinding,
                onScrubEnded: activeScrubDidEnd,
                adjustResistance: adjustResistance
            )
        case let .duration(input):
            ActiveDurationInstrument(
                input: input,
                stepMenu: stepMenu,
                weight: weightDisplayBinding,
                duration: durationBinding,
                onScrubEnded: activeScrubDidEnd,
                adjustResistance: adjustResistance
            )
        }
    }

    @ViewBuilder
    var effortSection: some View {
        if showsRIRControl {
            ActiveExerciseEffortSection(input: cardInput.effortAction, rir: rirBinding)
                .powerOn(3, animated: isActive)
        }
    }

    /// Identity and setup in the leading lane, aligned to the top; the set
    /// in the trailing lane, with the action at the bottom in thumb reach
    /// and the working values centered above it. At accessibility sizes
    /// each lane scrolls alone, as the column does.
    func splitContent(_ lanes: DashboardLanes) -> some View {
        let scrolls = dynamicTypeSize.isAccessibilitySize
        return WorkoutLaneSplit(lanes: lanes, scrolls: scrolls) {
            VStack(alignment: .leading, spacing: 0) {
                nameRow
                    .powerOn(0, animated: isActive)
                if let ledger = cardInput.ledger {
                    ActiveSetLedgerSummary(input: ledger)
                        .padding(.top, Space.sm)
                        .powerOn(1, animated: isActive)
                } else {
                    setPips
                        .padding(.top, Space.sm)
                        .powerOn(1, animated: isActive)
                    configurationSection
                        .padding(.top, Space.xl)
                        .powerOn(2, animated: isActive)
                }
            }
            .padding(.vertical, scrolls ? Space.sm : 0)
            .frame(maxHeight: scrolls ? nil : .infinity, alignment: .top)
        } trailing: {
            VStack(alignment: .leading, spacing: 0) {
                if let ledger = cardInput.ledger {
                    ledgerList(ledger, scrolls: !scrolls)
                } else {
                    metricInstrument
                        .padding(.vertical, density.instrumentPadding)
                        .frame(maxHeight: scrolls ? nil : .infinity)
                    effortSection
                }
                actionArea
                    .padding(.top, Space.md)
                    .powerOn(showsRIRControl ? 4 : 3, animated: isActive)
            }
            .padding(.vertical, scrolls ? Space.sm : 0)
            .frame(maxHeight: scrolls ? nil : .infinity, alignment: .top)
        }
        // Keep enlarged controls above the page dots, as the column does.
        .padding(.bottom, scrolls ? Space.tapMin : 0)
    }

    var actionArea: some View {
        ActiveExerciseActionArea(
            input: cardInput.effortAction,
            addSet: addSet,
            completeSet: { id in
                guard let set = workoutSet(id: id) else { return }
                handleSetToggle(set)
            },
            continueWorkout: { pageIndex in
                onContinueRequested?(pageIndex)
            }
        )
    }
}
