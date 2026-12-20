//
//  MovementCoreReach.swift
//  vivobody
//

import SceneKit

struct MovementCoreReach: MovementRecipe {
    let movement: Demonstration

    var camera: (target: Point3, height: Float, width: Float, elevation: Float, angle: Double) {
        switch movement {
        case .birdDog: ([0, 0.35, 0.10], 0.66, 1.26, 0.26, 1.18)
        case .deadBug: ([0, 0.39, -0.15], 0.69, 1.22, 0.36, 1.22)
        case .plankReach: ([0, 0.27, 0.09], 0.58, 1.18, 0.28, 1.10)
        case .plankTap: ([0, 0.34, -0.07], 0.62, 1.00, 0.14, 0.65)
        default: ([0, 0.38, -0.09], 0.65, 1.00, 0.24, 1.03)
        }
    }

    private let headRadius: Float = 0.07

    func legs(_ j: MovementJoints, _ t: Float, other: Bool) -> MovementJoints.Legs {
        let thigh = simd_distance(j.hip, j.knee)
        let shin = simd_distance(j.knee, j.ankle)
        let torso = j.shoulder - j.hip
        let reach = max(0, other ? t : -t)
        switch movement {
        case .birdDog:
            let hip = Point3(j.hip.x, 0.053 + thigh, 0)
            let angle = Float.pi / 2 * reach
            let knee = hip + Point3(0, -cos(angle), -sin(angle)) * thigh
            let lift = 0.17 - 0.15 * reach
            let foot = knee + Point3(0, sin(lift), -cos(lift)) * shin
            let pitch = acos((j.armLength + 0.027 - hip.y) / hypot(torso.y, torso.z)) - atan2(torso.z, torso.y)
            return .init(hip: hip, knee: knee, ankle: foot, trunk: simd_quatf(angle: pitch, axis: [1, 0, 0]),
                         footPitch: 2.86 - 0.75 * reach)
        case .deadBug:
            let hip = Point3(j.hip.x, 0.14, 0)
            let angle = 1.54 * reach
            let knee = hip + Point3(0, cos(angle), sin(angle)) * thigh
            let drop = 0.09 * reach
            let foot = knee + Point3(0, -sin(drop), cos(drop)) * shin
            return .init(hip: hip, knee: knee, ankle: foot, trunk: simd_quatf(angle: -.pi / 2, axis: [1, 0, 0]),
                         footPitch: -.pi / 2 + drop)
        default:
            let ankle = Point3(movement == .plankTap ? 0.14 : 0.18, 0.22, -0.91)
            let height: Float = switch movement {
            case .plankReach: simd_distance(j.shoulder, j.elbow) + 0.043
            case .plankRow: sqrt(j.armLength * j.armLength - 0.03 * 0.03) + headRadius + 0.078
            default: j.armLength + 0.027
            }
            // Spreading the feet shortens the leg projection in the sagittal plane.
            let dx = (j.hip.x - ankle.x) / (thigh + shin)
            let run = sqrt(1 - dx * dx)
            let length = (thigh + shin) * run + torso.y
            let pitch = acos((height - ankle.y) / hypot(length, torso.z)) - atan2(torso.z, length)
            let up = Point3(dx, run * cos(pitch), run * sin(pitch))
            let knee = ankle + up * shin
            return .init(hip: knee + up * thigh, knee: knee, ankle: ankle,
                         trunk: simd_quatf(angle: pitch, axis: [1, 0, 0]), footPitch: 1.45)
        }
    }

    func openHand(other _: Bool) -> Bool {
        movement != .plankRow
    }

    func fingers(_ forearm: Point3, other _: Bool) -> Point3 {
        switch movement {
        case .plankRow: [0, -1, 0]
        case .birdDog, .plankReach: [0, 0, 1]
        case .plankTap: simd_normalize(Point3(0.75 * forearm.x, max(0, 1.55 * forearm.y), 0.47))
        default: forearm
        }
    }

    func arm(_ j: MovementJoints, _ t: Float, legs: MovementJoints.Legs, other: Bool) -> MovementJoints.Arm {
        let shoulder = legs.torsoPoint(j.shoulder - j.hip)
        let reach = max(0, other ? -t : t)
        let upper: Point3
        let lower: Point3
        let palm: Point3
        switch movement {
        case .deadBug:
            let angle = 1.52 * reach
            upper = [0, cos(angle), -sin(angle)]
            lower = upper
            palm = [-1, 0, 0]
        case .plankTap:
            let rise = (j.armLength - 0.184) * reach * reach
            let wrist = shoulder + Point3(-0.205 * reach, rise - j.armLength, -0.018 * reach)
            return j.anchoredArm(shoulder, wrist, pole: [0.45, -1, -0.55],
                                 palm: [-0.55 * reach, 1.85 * reach - 1, -0.68])
        case .plankRow:
            let start = Point3(0.03, headRadius + 0.078 - shoulder.y, 0)
            let finish = Point3(0.105, -0.31, -0.245)
            let offset = simd_mix(start, finish, Point3(repeating: reach * reach))
            return j.anchoredArm(shoulder, shoulder + offset, pole: [0.34, 0, -1], palm: [-1, 0, 0])
        default:
            let plank = movement == .plankReach
            let angle = (Float.pi / 2 + (plank ? 0.08 : 0)) * reach
            upper = [0, -cos(angle), sin(angle)]
            let tilt = -0.065 + 0.145 * reach
            lower = plank ? [0, sin(tilt), cos(tilt)] : upper
            palm = [0, -1, -0.5]
        }
        let elbow = shoulder + upper * simd_distance(j.shoulder, j.elbow)
        return .init(shoulder: shoulder, elbow: elbow, wrist: elbow + lower * simd_distance(j.elbow, j.wrist), palm: palm)
    }

    func install(_ root: SCNNode, grips: [SCNNode]) -> MovementDrive {
        if movement == .plankRow {
            let weight = SCNNode()
            weight.round(.nickel, 0.015, 0.146)
            for sign: Float in [-1, 1] {
                weight.round(.steel, 0.023, 0.012, at: [0, sign * 0.067, 0])
                weight.block(.rubber, [2 * headRadius, 0.064, 2 * headRadius], [0, sign * 0.104, 0], bevel: 0.016)
                weight.round(.steel, 0.044, 0.004, at: [0, sign * 0.136, 0])
                weight.round(.nickel, 0.017, 0.005, at: [0, sign * 0.138, 0])
            }
            for grip in grips {
                root.addChildNode(grip)
                grip.addChildNode(weight.flattenedClone())
            }
        }
        return { _, _, _ in }
    }
}
