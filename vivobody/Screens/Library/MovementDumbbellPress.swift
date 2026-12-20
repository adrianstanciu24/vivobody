//
//  MovementDumbbellPress.swift
//  vivobody
//

import SceneKit

struct MovementDumbbellPress: MovementRecipe {
    let movement: Demonstration

    private let recline: Float = -.pi / 12

    var camera: (target: Point3, height: Float, width: Float, elevation: Float, angle: Double) {
        switch movement {
        case .oneBench: ([0, 0.61, -0.02], 0.94, 0.94, 0.30, 1.08)
        case .oneSeated: ([0, 0.85, 0.07], 1.03, 0.70, 0.11, 0.67)
        case .oneKneeling: ([0, 0.87, 0.05], 1.02, 0.75, 0.10, 0.84)
        case .oneRaise: ([0.24, 0.92, 0], 1.07, 0.76, 0.10, 0.22)
        case .oneShrug: ([0, 0.92, 0], 1.06, 0.58, 0.06, 0.36)
        case .oneRow: ([-0.09, 0.56, 0.15], 0.81, 0.92, 0.28, 1.11)
        default: ([0, 1.06, 0], 1.19, 0.62, 0.05, 0.42)
        }
    }

    func legs(_ j: MovementJoints, _: Float, other: Bool) -> MovementJoints.Legs {
        switch movement {
        case .oneBench:
            return j.legs(.flatFly, 0)
        case .oneSeated:
            return j.supportedLeg([j.hip.x, 0.54, 0], foot: [0.22, j.ankle.y, 0.50], pitch: recline)
        case .oneKneeling:
            let knee = Point3(j.hip.x, 0.053, 0)
            let hip = knee + Point3(0, simd_distance(j.hip, j.knee), 0)
            if other {
                return j.supportedLeg(hip, foot: [0.14, j.ankle.y, 0.46], pitch: 0)
            }
            let pitch: Float = 1.34
            let toeOffset = simd_quatf(angle: pitch, axis: [1, 0, 0]).act([0, 0.058, -0.21])
            let rise = 0.01 + toeOffset.y - knee.y
            let run = sqrt(simd_distance_squared(j.knee, j.ankle) - rise * rise)
            return MovementJoints.Legs(hip: hip, knee: knee, ankle: knee + Point3(0, rise, -run),
                                       trunk: simd_quatf(angle: 0, axis: [1, 0, 0]), footPitch: pitch)
        case .oneRow:
            return j.stance(width: 0.18, shin: 12, thigh: -38, depth: 1, lean: 1.49)
        default:
            return j.stance(width: 0.13, shin: 0, thigh: 0, depth: 0, lean: 0)
        }
    }

    func openHand(other: Bool) -> Bool {
        other
    }

    func fingers(_ forearm: Point3, other: Bool) -> Point3 {
        if other {
            switch movement {
            case .oneRow: return [0, 0, 1]
            case .oneBench: return [-1, 0, 0]
            default: return simd_normalize(forearm)
            }
        }
        switch movement {
        case .oneRaise, .oneShrug: return simd_normalize(forearm)
        case .oneRow: return [0, -1, 0]
        default: return [0, 1, 0]
        }
    }

    func arm(_ j: MovementJoints, _ t: Float, legs: MovementJoints.Legs, other: Bool) -> MovementJoints.Arm {
        let origin = legs.torsoPoint(j.shoulder - j.hip)
        if other {
            switch movement {
            case .oneRow:
                return j.anchoredArm(origin, [0.34, 0.437, 0.28], pole: [0.4, 0, -1], palm: [0, -1, 0])
            case .oneBench:
                return j.anchoredArm(origin, [0.126, 0.67, -0.107], pole: [1, -0.1, 0.2], palm: [0, -1, 0])
            default:
                let elbow = origin + simd_normalize(Point3(0.20, -1, 0.03)) * simd_distance(j.shoulder, j.elbow)
                let wrist = elbow + simd_normalize(Point3(0.12, -1, 0.26)) * simd_distance(j.elbow, j.wrist)
                return MovementJoints.Arm(shoulder: origin, elbow: elbow, wrist: wrist, palm: [-1, 0, 0])
            }
        }

        switch movement {
        case .oneRaise, .oneShrug:
            let raise = movement == .oneRaise
            let shoulder = origin + Point3(0, raise ? 0 : 0.073 * t, 0)
            let angle: Float = raise ? 0.32 + (.pi / 2 - 0.32) * t : 0.27
            let lower = raise ? angle - 0.10 : angle
            let elbow = shoulder + Point3(sin(angle), -cos(angle), 0) * simd_distance(j.shoulder, j.elbow)
            let wrist = elbow + Point3(sin(lower), -cos(lower), 0) * simd_distance(j.elbow, j.wrist)
            return MovementJoints.Arm(shoulder: shoulder, elbow: elbow, wrist: wrist, palm: [-cos(lower), -sin(lower), 0])
        case .oneRow:
            let shoulder = origin + Point3(0, 0.046 * t - 0.023, 0)
            let hang = simd_normalize(Point3(0.15, -1, 0.04)) * j.armLength
            let pull = Point3(0.155, -0.14, -0.15)
            var path = simd_mix(hang, pull, Point3(repeating: t))
            path.z += 0.13 * t * (1 - t)
            return j.anchoredArm(shoulder, shoulder + path, pole: [0.45, 0, -1], palm: [-1, 0, 0])
        default:
            return press(j, t, origin: origin)
        }
    }

    private func press(_ j: MovementJoints, _ t: Float, origin: Point3) -> MovementJoints.Arm {
        let (start, axis, pole): (Point3, Point3, Point3) = switch movement {
        case .oneBench: ([0.16, 0.103, 0.164], [0, 1, 0], [1, -1, 1])
        case .oneStanding: ([0.196, 0.073, 0.105], [0.03, 1, 0.11], [1, -1, 0.54])
        default: ([0.14, 0.07, 0.177], [0.05, 1, 0.16], [0.78, -1, 1])
        }
        let lift: Float = movement == .oneBench ? 0 : 0.036 * t
        let shoulder = origin + Point3(0, lift, 0)
        let end = simd_normalize(axis) * j.armLength
        // Converge late so the load clears the head and stays over the elbow through midrange.
        let path = simd_mix(start, end, Point3(t * t, t, t * t))
        let palm: Point3 = movement == .oneStanding ? [0, 0, 1] : [-1, 0, 0]
        return j.anchoredArm(shoulder, shoulder + path, pole: pole, palm: palm)
    }

    func install(_ root: SCNNode, grips: [SCNNode]) -> MovementDrive {
        root.addChildNode(grips[0])
        grips[0].addChildNode(MovementEquipment.dumbbell())
        switch movement {
        case .oneBench, .oneRow:
            let bench = MovementEquipment.support(.flatFly)
            if movement == .oneRow {
                bench.simdPosition = [-0.42, 0, 0.41]
            }
            root.addChildNode(bench)
        case .oneSeated:
            let seat = MovementEquipment.seat(.overheadExtension)
            let tilt = simd_quatf(angle: .pi / 2 + recline, axis: [1, 0, 0])
            let center = Point3(0, 0.54, 0) + tilt.act([0, -0.176, -0.24])
            seat.block(.padding, [0.30, 0.074, 0.71], center, bevel: 0.028).simdOrientation = tilt
            seat.block(.steel, [0.07, 0.48, 0.07], [0, 0.26, -0.18])
            root.addChildNode(seat)
        default:
            break
        }
        return { _, _, _ in }
    }
}
