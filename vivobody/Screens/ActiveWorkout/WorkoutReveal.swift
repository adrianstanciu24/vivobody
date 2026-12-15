//
//  WorkoutReveal.swift
//  vivobody
//
//  A completed live receipt shows the strongest authored role for each
//  muscle used by a logged exercise, independent of its load or rep count.
//

import SwiftUI
import VivoKit

struct WorkoutReveal: View {
    let session: WorkoutSession
    let sculpture: WorkoutSculpture
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let exercises = session.orderedExercises
        let height: CGFloat = typeSize.isAccessibilitySize ? 180 : 256
        ZStack {
            // The pager mounts the receipt before it is selected. Reserve the
            // space but don't move the active exercise's camera off screen.
            if session.activeExerciseIndex == exercises.count, session.pendingPRValue == nil, !session.isResting {
                let involvement = Muscle.Involvement(contributions: exercises
                    .filter { $0.sets.contains(where: \.isCompleted) }
                    .flatMap(\.muscleInvolvement.contributions))
                let rear = ThermalFocus.Pose.framing(involvement).angle > 0
                let pose = ThermalFocus.Pose(angle: rear ? 2.94 : -0.2, y: 0.9, field: 30.6)
                RadialGradient(colors: [Ink.primary.opacity(0.26), .clear],
                               center: .center, startRadius: 0, endRadius: height * 0.5)
                RotatableBodyModel(
                    renderHeight: height,
                    channels: involvement.anatomyNodeChannels,
                    thermal: ThermalFocus(pose: pose, exerciseID: nil, history: false, pick: nil),
                    workoutSculpture: sculpture
                )
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: height)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .transition(.identity)
    }
}
