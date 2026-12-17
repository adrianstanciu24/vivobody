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

    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let involvement = exercise.muscleInvolvement
        GeometryReader { proxy in
            let height = min(proxy.size.height * 0.78, proxy.size.width * 1.48)
            let pose = mark(involvement, aspect: height > 0 ? proxy.size.width / height : 1)
            ZStack {
                RadialGradient(colors: [Ink.primary.opacity(0.11), .clear],
                               center: UnitPoint(x: 0.82, y: 0.40),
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
                    .init(color: .black.opacity(0.19), location: 0.49),
                    .init(color: .black.opacity(0.48), location: 0.67),
                    .init(color: .black, location: 0.82)
                ], startPoint: .leading, endPoint: .trailing)
            }
            .mask {
                LinearGradient(stops: [
                    .init(color: .clear, location: 0),
                    .init(color: .black, location: 0.23),
                    .init(color: .black, location: 0.60),
                    .init(color: .black.opacity(0.25), location: 0.77),
                    .init(color: .clear, location: 0.91)
                ], startPoint: .top, endPoint: .bottom)
            }
            .mask {
                Canvas { context, size in
                    context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.black))
                    context.blendMode = .destinationOut
                    var dots = Path()
                    for row in 0 ..< Int(size.height / 4) {
                        for column in 0 ..< Int(size.width / 4) {
                            dots.addEllipse(in: CGRect(x: CGFloat(column * 4 + row % 2 * 2), y: CGFloat(row * 4), width: 1.6, height: 1.6))
                        }
                    }
                    context.fill(dots, with: .color(.black.opacity(0.32)))
                }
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
        return 1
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
        return ThermalFocus.Pose(angle: angle, y: y, field: field, x: -Float(span * 0.265) - offset)
    }
}
