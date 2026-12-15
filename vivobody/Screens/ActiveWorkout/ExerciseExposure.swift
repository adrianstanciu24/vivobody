//
//  ExerciseExposure.swift
//  vivobody
//
//  The workout's camera stays behind the pager. Only the landed exercise
//  directs the scene; a scrub or a pre-mounted neighbor cannot retarget it.
//

import SwiftUI
import VivoKit

struct ExerciseExposure: View {
    let sculpture: WorkoutSculpture
    let exercise: Exercise
    let visible: Bool
    let finished: Bool

    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let involvement = exercise.muscleInvolvement
        GeometryReader { proxy in
            let height = min(proxy.size.height * 0.76, proxy.size.width * 1.35)
            let pose = mark(involvement, aspect: height > 0 ? proxy.size.width / height : 1)
            ZStack {
                RadialGradient(colors: [Ink.primary.opacity(0.22), .clear],
                               center: UnitPoint(x: 0.88, y: 0.40),
                               startRadius: 0, endRadius: proxy.size.width * 0.66)
                RotatableBodyModel(
                    renderHeight: height,
                    channels: involvement.anatomyNodeChannels,
                    thermal: ThermalFocus(pose: pose, exerciseID: exercise.id, history: false, pick: nil),
                    thermalVisible: visible,
                    workoutSculpture: sculpture
                )
            }
            .frame(height: height)
            .mask {
                LinearGradient(stops: [
                    .init(color: .clear, location: 0.31),
                    .init(color: .black.opacity(0.14), location: 0.52),
                    .init(color: .black.opacity(0.36), location: 0.69),
                    .init(color: .black, location: 0.85)
                ], startPoint: .leading, endPoint: .trailing)
            }
            .mask {
                LinearGradient(stops: [
                    .init(color: .clear, location: 0),
                    .init(color: .black, location: 0.28),
                    .init(color: .black, location: 0.62),
                    .init(color: .black.opacity(0.25), location: 0.82),
                    .init(color: .clear, location: 0.96)
                ], startPoint: .top, endPoint: .bottom)
            }
            .opacity(opacity)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var opacity: Double {
        if finished || typeSize.isAccessibilitySize {
            return 0.16
        }
        if contrast == .increased {
            return 0.30
        }
        return scheme == .dark ? 1 : 0.68
    }

    private func mark(_ involvement: Muscle.Involvement, aspect: CGFloat) -> ThermalFocus.Pose {
        let pose = ThermalFocus.Pose.framing(involvement)
        let rear = pose.angle > 0
        let field: CGFloat
        let y: Float
        var offset: Float = 0
        switch exercise.group {
        case .chest:
            (field, y) = (11.6, 1.36)
        case .back:
            (field, y) = (13, involvement.primary.contains(.lumbarExtensors) ? 1.13 : 1.32)
        case .legs:
            (field, y) = involvement.primary.isEmpty && involvement.secondary.isEmpty
                ? (15.5, 0.65) : (pose.field, pose.y)
        case .arms:
            (field, y) = (11.6, 1.27)
            offset = 0.13
        case .shoulders:
            (field, y) = (11.4, 1.41)
            offset = 0.09
        case .core:
            (field, y) = (11.6, 1.12)
        }
        // Project the working area into the right third at any lane width.
        let span = 2 * 3.70 * tan(field * .pi / 360) * aspect
        let angle: Float = exercise.group == .back && !rear ? 2.72 : pose.angle
        return ThermalFocus.Pose(angle: angle, y: y, field: field, x: -Float(span * 0.32) - offset)
    }
}
