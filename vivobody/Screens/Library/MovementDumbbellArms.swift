//
//  MovementDumbbellArms.swift
//  vivobody
//

import SceneKit

struct MovementDumbbellArms: MovementRecipe {
    let movement: Demonstration

    var camera: (target: Point3, height: Float, width: Float, elevation: Float, angle: Double) {
        switch movement {
        case .concentration: ([0, 0.47, 0.34], 0.68, 0.66, 0.31, 0.62)
        case .onePreacher: ([0, 0.67, 0.18], 0.81, 0.63, 0.19, 1.04)
        case .pronation, .supination: ([0.05, 0.65, 0.19], 0.88, 0.64, 0.23, 0.49)
        case .oneSkull: ([0, 0.56, -0.10], 0.81, 1.03, 0.36, 1.86)
        case .oneOverhead: ([0, 0.86, 0.09], 1.05, 0.63, 0.09, 1.19)
        case .kickback: ([0, 0.51, 0.21], 0.77, 0.82, 0.21, 1.25)
        default: ([0, 0.89, 0.04], 1.04, 0.56, 0.08, 0.89)
        }
    }

    func legs(_ j: MovementJoints, _: Float, other: Bool) -> MovementJoints.Legs {
        switch movement {
        case .oneCurl:
            return j.legs(.curl, 0)
        case .oneSkull:
            return j.legs(.benchPress, 0)
        case .concentration:
            let hip = Point3(j.hip.x, 0.54, 0)
            let ankle = Point3(0.365, j.ankle.y, 0.44)
            let lengths = (simd_distance(j.hip, j.knee), simd_distance(j.knee, j.ankle))
            let knee = j.bend(hip, ankle, lengths: lengths, pole: [0.55, 0, 1])
            return .init(hip: hip, knee: knee, ankle: ankle,
                         trunk: simd_quatf(angle: 1.27, axis: [1, 0, 0]), footYaw: 0.44)
        case .kickback:
            let foot = other ? Point3(0.18, j.ankle.y, 0.44) : Point3(0.15, j.ankle.y, -0.375)
            return j.supportedLeg([j.hip.x, 0.78, 0], foot: foot, pitch: 1.41)
        default:
            return j.legs(.overheadExtension, 0)
        }
    }

    func openHand(other: Bool) -> Bool {
        other
    }

    func fingers(_ forearm: Point3, other: Bool) -> Point3 {
        if other {
            switch movement {
            case .kickback: return simd_normalize([0, -0.57, 0.82])
            case .concentration: return simd_normalize([0.33, -0.45, 0.83])
            case .oneSkull: return simd_normalize([-0.86, 0, 0.51])
            case .oneOverhead, .pronation, .supination: return simd_normalize([-0.12, -0.33, 0.94])
            default: break
            }
        }
        return simd_normalize(forearm)
    }

    private func freeArm(_ j: MovementJoints, shoulder: Point3) -> MovementJoints.Arm {
        let wrist: Point3
        let pole: Point3
        let palm: Point3
        switch movement {
        case .oneCurl:
            wrist = shoulder + Point3(0.079, -0.505, 0.087)
            pole = [0.2, 0, -1]
            palm = [-1, 0, 0]
        case .oneSkull:
            wrist = [0.117, 0.677, -0.028]
            pole = [1, -0.2, 0]
            palm = [0, -1, 0]
        case .kickback:
            wrist = [0.15, 0.612, 0.279]
            pole = [0.5, 0, -1]
            palm = [0, -0.82, -0.57]
        case .concentration:
            wrist = [0.285, 0.625, 0.26]
            pole = [0.65, 0, -1]
            palm = [0, -1, -0.54]
        default:
            wrist = [0.166, 0.63, 0.225]
            pole = [0.6, 0, -1]
            palm = [0, -1, -0.35]
        }
        return j.anchoredArm(shoulder, wrist, pole: pole, palm: simd_normalize(palm))
    }

    func arm(_ j: MovementJoints, _ t: Float, legs: MovementJoints.Legs, other: Bool) -> MovementJoints.Arm {
        let shoulder = legs.torsoPoint(j.shoulder - j.hip)
        if other, movement != .onePreacher {
            return freeArm(j, shoulder: shoulder)
        }

        let upper: Point3
        let lower: Point3
        let palm: Point3
        switch movement {
        case .pronation, .supination:
            upper = simd_normalize([0.24, -1, 0.13])
            lower = [0, 0, 1]
            let turn = t * Float.pi / 2
            palm = [-sin(turn), movement == .pronation ? cos(turn) : -cos(turn), 0]
        case .oneSkull, .oneOverhead:
            let lying = movement == .oneSkull
            let start: Float = lying ? 0 : 0.16
            let bend = start + (lying ? 1.94 : 2.18) * t
            let back = simd_normalize(Point3(lying ? 0.22 : 0, 0, -1))
            let up = Point3(0, 1, 0)
            upper = up * cos(start) + back * sin(start)
            lower = up * cos(bend) + back * sin(bend)
            palm = simd_cross(up, back)
        case .kickback:
            let rear = legs.trunk.act(Point3(0, -1, 0))
            upper = simd_normalize(rear + Point3(0.26, 0, 0))
            let down = legs.trunk.act(Point3(0, 0, 1))
            let extensionAngle = t * Float.pi / 2
            lower = down * cos(extensionAngle) + upper * sin(extensionAngle)
            palm = simd_cross(upper, down)
        default:
            let forward: Point3
            let angle: Float
            switch movement {
            case .onePreacher:
                upper = [0, -sin(0.731), cos(0.731)]
                forward = [0, cos(0.731), sin(0.731)]
                angle = other ? 0.53 : 0.09 + 1.99 * t
            case .concentration:
                upper = simd_normalize([0.14, -0.98, -0.12])
                let inward = Point3(-0.48, 0, 0.877)
                forward = simd_normalize(inward - upper * simd_dot(inward, upper))
                angle = 0.40 + 1.71 * t
            default:
                upper = simd_normalize([0.33, -1, 0])
                forward = [0, 0, 1]
                angle = 0.34 + 1.97 * t
            }
            lower = upper * cos(angle) + forward * sin(angle)
            palm = other ? [-1, 0, 0] : forward * cos(angle) - upper * sin(angle)
        }
        let elbow = shoulder + upper * simd_distance(j.shoulder, j.elbow)
        let wrist = elbow + lower * simd_distance(j.elbow, j.wrist)
        return .init(shoulder: shoulder, elbow: elbow, wrist: wrist, palm: palm)
    }

    func install(_ root: SCNNode, grips: [SCNNode]) -> MovementDrive {
        let grip = grips[0]
        root.addChildNode(grip)
        switch movement {
        case .oneSkull:
            root.addChildNode(MovementEquipment.support(.flatFly))
        case .onePreacher:
            root.addChildNode(MovementEquipment.seat(.preacher))
        case .concentration, .oneOverhead:
            root.addChildNode(MovementEquipment.seat(.overheadExtension))
        case .pronation, .supination:
            root.addChildNode(MovementEquipment.seat(.overheadExtension))
            return installForearmStation(root, grip: grip)
        default: break
        }
        grip.addChildNode(MovementEquipment.dumbbell())
        return { _, _, _ in }
    }

    private func installForearmStation(_ root: SCNNode, grip: SCNNode) -> MovementDrive {
        root.block(.padding, [0.29, 0.05, 0.26], [0.295, 0.716, 0.08], bevel: 0.018)
        root.block(.steel, [0.26, 0.028, 0.23], [0.295, 0.677, 0.08])
        root.block(.steel, [0.056, 0.65, 0.056], [0.394, 0.338, 0.08])
        root.block(.steel, [0.24, 0.034, 0.36], [0.394, 0.017, 0.08])

        // A transverse grip lets the plate post start vertical even with a horizontal palm.
        grip.round(.nickel, 0.014, 0.15).eulerAngles.z = .pi / 2
        for side: Float in [-1, 1] {
            grip.block(.steel, [0.018, 0.027, 0.11], [side * 0.073, 0, 0.047])
        }
        grip.block(.steel, [0.16, 0.027, 0.021], [0, 0, 0.094])
        grip.round(.nickel, 0.013, 0.19, at: [0, 0.095, 0.094])
        grip.round(.steel, 0.026, 0.014, at: [0, 0.116, 0.094])
        for height: Float in [0.134, 0.157] {
            grip.round(.rubber, 0.062, 0.022, at: [0, height, 0.094], bevel: 0.003)
        }
        grip.round(.steel, 0.025, 0.015, at: [0, 0.176, 0.094], sides: 8)

        let sign: Float = movement == .pronation ? 1 : -1
        return { _, arm, _ in
            let up = arm.palm * sign
            let forward = simd_normalize(arm.wrist - arm.elbow)
            let axes = simd_float3x3(simd_cross(up, forward), up, forward)
            grip.simdOrientation = simd_quatf(axes)
        }
    }
}
