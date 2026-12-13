//
//  WorkoutPresentationModifier.swift
//  vivobody
//
//  Presents the workout screen over the shell: the active workout while it
//  is expanded, and an archived workout while it is open for editing. Each
//  is a .large sheet, or a full-window cover on a window that splits the
//  dashboards or a device with a hinge. A presentation latch keeps one
//  style through a fold or an unfold, so the workout only resizes.
//

import SwiftUI

struct WorkoutPresentationModifier: ViewModifier {
    let workout: WorkoutSessionController
    let displayLayout: AppDisplayLayout
    let hasHinge: Bool
    let transitionNamespace: Namespace.ID
    let transitionSource: ActiveWorkoutTransitionSource

    @State private var workoutPresentation = ActiveWorkoutPresentationLatch()
    @State private var editingPresentation = ActiveWorkoutPresentationLatch()

    func body(content: Content) -> some View {
        content
            .onChange(of: workout.isWorkoutExpanded, initial: true) { _, isExpanded in
                workoutPresentation.update(
                    isExpanded: isExpanded,
                    layout: displayLayout,
                    hasHinge: hasHinge
                )
            }
            .sheet(
                isPresented: workoutExpansion(presentedAs: .sheet),
                onDismiss: { workout.finalizePendingDiscard() }
            ) {
                if let session = workout.activeSession {
                    activeWorkoutScreen(session, onMinimize: { workout.minimizeWorkout() })
                        .environment(
                            \.appDisplayLayout,
                            ActiveWorkoutPresentation.sheet.contentLayout(for: displayLayout)
                        )
                        .presentationDetents([.large])
                        // The PR moment is accessibility-modal as well as visual:
                        // remove the system grabber so it cannot become a second
                        // VoiceOver dismissal target while the celebration owns
                        // the sheet. Resting workouts remain minimizable.
                        .presentationDragIndicator(
                            session.pendingPRValue == nil ? .visible : .hidden
                        )
                }
            }
            .fullScreenCover(
                isPresented: workoutExpansion(presentedAs: .cover),
                onDismiss: { workout.finalizePendingDiscard() }
            ) {
                if let session = workout.activeSession {
                    activeWorkoutScreen(
                        session,
                        onMinimize: { workout.minimizeWorkout() }
                    )
                    .environment(
                        \.appDisplayLayout,
                        ActiveWorkoutPresentation.cover.contentLayout(for: displayLayout)
                    )
                    .navigationTransition(
                        .zoom(sourceID: transitionSource, in: transitionNamespace)
                    )
                }
            }
            .onChange(of: workout.editingSession?.id, initial: true) { _, id in
                editingPresentation.update(
                    isExpanded: id != nil,
                    layout: displayLayout,
                    hasHinge: hasHinge
                )
            }
            .sheet(isPresented: editingExpansion(presentedAs: .sheet)) {
                if let session = workout.editingSession {
                    editingWorkoutScreen(session)
                        .environment(
                            \.appDisplayLayout,
                            ActiveWorkoutPresentation.sheet.contentLayout(for: displayLayout)
                        )
                        .presentationDetents([.large])
                        .presentationDragIndicator(.visible)
                }
            }
            .fullScreenCover(isPresented: editingExpansion(presentedAs: .cover)) {
                if let session = workout.editingSession {
                    editingWorkoutScreen(session)
                        .environment(
                            \.appDisplayLayout,
                            ActiveWorkoutPresentation.cover.contentLayout(for: displayLayout)
                        )
                }
            }
    }

    /// Presented only while the workout is expanded in the latched
    /// presentation. Dismissal by gesture minimizes the workout.
    private func workoutExpansion(
        presentedAs presentation: ActiveWorkoutPresentation
    ) -> Binding<Bool> {
        Binding(
            get: {
                workout.isWorkoutExpanded
                    && workoutPresentation.presentation(
                        for: displayLayout,
                        hasHinge: hasHinge
                    ) == presentation
            },
            set: { isPresented in
                if !isPresented {
                    workout.isWorkoutExpanded = false
                }
            }
        )
    }

    /// Presented while an archived workout is open for editing. A swipe-down
    /// finishes the edit, since every change is already saved.
    private func editingExpansion(
        presentedAs presentation: ActiveWorkoutPresentation
    ) -> Binding<Bool> {
        Binding(
            get: {
                workout.editingSession != nil
                    && editingPresentation.presentation(
                        for: displayLayout,
                        hasHinge: hasHinge
                    ) == presentation
            },
            set: { isPresented in
                if !isPresented {
                    workout.finishEditing()
                }
            }
        )
    }

    private func activeWorkoutScreen(
        _ session: WorkoutSession,
        onMinimize: (() -> Void)?
    ) -> some View {
        workoutScreen(
            session,
            isEditingArchive: false,
            onDismiss: { workout.dismissActiveWorkout() },
            onDiscard: { workout.discardActiveWorkout() },
            onMinimize: onMinimize
        )
    }

    private func editingWorkoutScreen(_ session: WorkoutSession) -> some View {
        workoutScreen(
            session,
            isEditingArchive: true,
            onDismiss: { workout.finishEditing() },
            onDiscard: nil,
            onMinimize: nil
        )
    }

    private func workoutScreen(
        _ session: WorkoutSession,
        isEditingArchive: Bool,
        onDismiss: @escaping () -> Void,
        onDiscard: (() -> Void)?,
        onMinimize: (() -> Void)?
    ) -> some View {
        ActiveWorkoutScreen(
            session: session,
            isEditingArchive: isEditingArchive,
            onDismiss: onDismiss,
            onDiscard: onDiscard,
            onMinimize: onMinimize,
            onSessionUpdate: {
                workout.saveActiveSessionChanges(for: session.id)
            },
            onScrubEnded: {
                workout.saveSettledScrub(for: session.id)
            },
            onCompleteSet: { request, performMutation in
                workout.completeActiveSet(
                    request,
                    performMutation: performMutation
                )
            },
            onReplaceExercise: { exerciseID, item in
                replaceExercise(exerciseID, in: session, with: item)
            },
            onRemoveExercise: { exerciseID in
                workout.removeExercise(
                    sessionID: session.id,
                    exerciseID: exerciseID
                )
            },
            onMarkSetNotDone: { exerciseID, setID in
                workout.markSetNotDone(
                    sessionID: session.id,
                    exerciseID: exerciseID,
                    setID: setID
                )
            }
        )
        .saveErrorAlert(Bindable(workout).lastSaveError)
    }

    /// The substitution sheet shows its own save error, so the controller's
    /// error moves into the commit instead of reaching the screen's alert.
    private func replaceExercise(
        _ exerciseID: UUID,
        in session: WorkoutSession,
        with item: ExerciseCatalogItem
    ) -> ExerciseSubstitutionCommit {
        let result = workout.replacePendingExercise(
            sessionID: session.id,
            exerciseID: exerciseID,
            with: item
        )
        let error: SaveErrorBox?
        if result == .saveFailed {
            error = workout.lastSaveError
            workout.lastSaveError = nil
        } else {
            error = nil
        }
        return ExerciseSubstitutionCommit(
            result: result,
            saveError: error
        )
    }
}
