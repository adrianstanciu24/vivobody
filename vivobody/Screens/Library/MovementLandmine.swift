import SceneKit

struct MovementLandmine: MovementRecipe {
    let movement: Demonstration

    var camera: (target: Point3, height: Float, width: Float, elevation: Float, angle: Double) {
        switch movement {
        case .landmineRow: ([0, 0.73, -0.28], 0.92, 1.08, 0.26, 0.82)
        case .landmineHinge: ([-0.37, 0.74, -0.23], 1.17, 1.12, 0.15, -1.19)
        case .kneelingLandmine: ([0, 0.75, 0.71], 0.98, 1.14, 0.16, 0.63)
        default: ([0, 0.91, 0.58], 1.12, 1.06, 0.16, 0.68)
        }
    }

    private var pivot: Point3 {
        switch movement {
        case .landmineRow: [0, 0.085, -1.45]
        case .landmineHinge: [-2.30, 0.085, 0.10]
        case .kneelingLandmine: [0.149, 0.085, 2.052]
        case .singleLandmine: [0.149, 0.085, 1.816]
        default: [0, 0.085, 1.873]
        }
    }

    private let sleeve: Float = 2.13
    private let handle: Float = 1.70
    private let rise: Float = 0.075

    func legs(_ j: MovementJoints, _ t: Float, other: Bool) -> MovementJoints.Legs {
        switch movement {
        case .landmineRow:
            j.stance(width: 0.195, shin: 13, thigh: -31, depth: 1, lean: 0.99)
        case .landmineSquat:
            j.stance(width: 0.215, shin: 26, thigh: -85, depth: t, lean: 0.20 + 0.23 * sin(.pi * t) / max(t, 0.0001))
        case .singleLandmine:
            j.splitStance(front: other)
        case .kneelingLandmine:
            kneeling(j, front: other)
        case .landmineHinge:
            hinge(j, t, raised: other)
        default:
            j.stance(width: 0.14, shin: 4, thigh: 4, depth: 0, lean: 0)
        }
    }

    private func kneeling(_ j: MovementJoints, front: Bool) -> MovementJoints.Legs {
        let knee = Point3(j.hip.x, 0.053, 0)
        let hip = knee + Point3(0, simd_distance(j.hip, j.knee), 0)
        if front {
            return j.supportedLeg(hip, foot: [0.145, j.ankle.y, 0.465], pitch: 0)
        }
        let ankle = knee + Point3(0, sin(0.61), -cos(0.61)) * simd_distance(j.knee, j.ankle)
        return .init(hip: hip, knee: knee, ankle: ankle,
                     trunk: simd_quatf(angle: 0, axis: [1, 0, 0]), footPitch: 2.1)
    }

    private func hinge(_ j: MovementJoints, _ t: Float, raised: Bool) -> MovementJoints.Legs {
        let shin = simd_distance(j.knee, j.ankle)
        let thigh = simd_distance(j.hip, j.knee)
        let trunk = simd_quatf(angle: 1.69 * t, axis: [1, 0, 0])
        let foot = Point3(0.055, j.ankle.y, j.ankle.z)
        let shinAngle = 0.105 - 0.07 * t
        let thighAngle = 0.19 + 0.28 * t
        let knee = foot + Point3(0, cos(shinAngle), sin(shinAngle)) * shin
        let lateral = j.hip.x - foot.x
        let span = sqrt(thigh * thigh - lateral * lateral)
        let hip = Point3(j.hip.x, knee.y + span * cos(thighAngle), knee.z - span * sin(thighAngle))
        if !raised {
            return .init(hip: hip, knee: knee, ankle: foot, trunk: trunk)
        }
        let upper = 0.17 + 1.23 * t
        let lower = 0.66 + 0.93 * t
        let joint = hip + Point3(0, -cos(upper), -sin(upper)) * thigh
        let ankle = joint + Point3(0, -cos(lower), -sin(lower)) * shin
        return .init(hip: hip, knee: joint, ankle: ankle, trunk: trunk, footPitch: 0.18 + 1.25 * t)
    }

    private func freeHand(_ other: Bool) -> Bool {
        if movement == .landmineHinge {
            return !other
        }
        return other && (movement == .singleLandmine || movement == .kneelingLandmine)
    }

    func openHand(other: Bool) -> Bool {
        freeHand(other)
    }

    func fingers(_ forearm: Point3, other: Bool) -> Point3 {
        if freeHand(other) {
            return simd_normalize(forearm)
        }
        if movement == .landmineRow || movement == .landmineHinge {
            return [0, -1, 0]
        }
        return simd_normalize(Point3(0, 0.68, 0.733))
    }

    func arm(_ j: MovementJoints, _ t: Float, legs: MovementJoints.Legs, other: Bool) -> MovementJoints.Arm {
        let shoulder = legs.torsoPoint(j.shoulder - j.hip)
        if freeHand(other) {
            if movement != .landmineHinge {
                return j.restingArm(legs)
            }
            let wrist = shoulder + Point3(0.17 + 0.30 * t, -0.48 + 0.28 * t, 0.05)
            return j.anchoredArm(shoulder, wrist, pole: [0, 0, -1], palm: [-1, -t, 0])
        }
        let axis = direction(t, legs: legs, shoulder: shoulder)
        let grip: Point3
        let pole: Point3
        let palm: Point3
        switch movement {
        case .landmineRow:
            grip = pivot + axis * handle + Point3(0.112, rise * axis.z, -rise * axis.y)
            pole = [0.51, 0, -1]
            palm = [-1, 0, 0]
        case .landmineHinge:
            grip = (pivot + axis * sleeve) * Point3(-1, 1, 1)
            pole = [0.3, 0, -1]
            palm = [0, 0, -1]
        default:
            let offset: Float = movement == .landminePress || movement == .landmineSquat ? 0.022 : 0
            grip = pivot + axis * sleeve + Point3(offset, 0, 0)
            pole = [0.28, -1, 0]
            palm = [-1, 0, 0]
        }
        let wrist = grip - fingers(.zero, other: other) * 0.078 - palm * 0.030
        return j.anchoredArm(shoulder, wrist, pole: pole, palm: palm)
    }

    private func direction(_ t: Float, legs: MovementJoints.Legs, shoulder: Point3) -> Point3 {
        if movement == .landmineRow {
            let height = 0.584 + 0.325 * t - pivot.y
            let angle = asin(height / hypot(handle, rise)) - atan2(rise, handle)
            return [0, sin(angle), cos(angle)]
        }
        if movement == .landmineHinge {
            // The sleeve swings laterally as well as down. Intersect the bar and arm
            // reaches in the plane just ahead of the free-side shoulder.
            let dz = shoulder.z + 0.055 - pivot.z
            var dx: Float = 2.06
            var dy: Float = 0
            for _ in 0 ..< 5 {
                let lateral = pivot.x + dx + shoulder.x
                let drop = sqrt(0.521 * 0.521 - 0.085 * 0.085 - lateral * lateral)
                dy = shoulder.y - drop - 0.078 - pivot.y
                dx = sqrt(sleeve * sleeve - dy * dy - dz * dz)
            }
            return Point3(dx, dy, dz) / sleeve
        }
        let height: Float = switch movement {
        case .landmineSquat: legs.torsoPoint([0, 0.43, -0.055]).y
        case .singleLandmine: 1.40 + 0.316 * t
        case .kneelingLandmine: 1.024 + 0.394 * t
        default: 1.365 + 0.313 * t
        }
        let y = (height - pivot.y) / sleeve
        return [0, y, -sqrt(1 - y * y)]
    }

    func install(_ root: SCNNode, grips _: [SCNNode]) -> MovementDrive {
        let base = SCNNode()
        root.addChildNode(base)
        base.simdPosition = pivot
        if movement == .landmineHinge {
            base.eulerAngles.y = .pi / 2
        }
        base.block(.rubber, [0.25, 0.036, 0.29], [0, -0.067, 0])
        for x: Float in [-0.055, 0.055] {
            base.block(.steel, [0.021, 0.087, 0.095], [x, -0.014, 0])
        }
        base.round(.nickel, 0.017, 0.15).eulerAngles.z = .pi / 2
        let bar = SCNNode()
        root.addChildNode(bar)
        bar.simdPosition = pivot
        bar.round(.steel, 0.041, 0.20, at: [0, 0.10, 0], bevel: 0.005)
        bar.round(.nickel, 0.014, 1.60, at: [0, 1, 0])
        bar.round(.nickel, 0.025, 0.42, at: [0, 1.99, 0], bevel: 0.002)
        bar.round(.steel, 0.035, 0.028, at: [0, 1.78, 0])
        let row = movement == .landmineRow
        let plate: Float = row ? 2.04 : 1.82
        bar.round(.rubber, 0.14, 0.052, at: [0, plate, 0], bevel: 0.006)
        bar.round(.steel, 0.091, 0.055, at: [0, plate, 0], bevel: 0.003)
        bar.round(.nickel, 0.041, 0.065, at: [0, plate, 0])
        bar.round(.rubber, 0.034, 0.032, at: [0, plate + 0.048, 0], bevel: 0.003)
        if row {
            bar.round(.steel, 0.027, 0.12, at: [0, handle, 0])
            bar.block(.steel, [0.024, 0.042, rise], [0, handle, -rise / 2])
            bar.block(.steel, [0.024, 0.17, 0.024], [0, handle, -rise])
            for side: Float in [-1, 1] {
                bar.round(.rubber, 0.016, 0.17, at: [side * 0.112, handle, -rise])
                bar.block(.nickel, [0.25, 0.02, 0.023], [0, handle + side * 0.085, -rise])
            }
        }
        return { legs, arm, t in
            let axis = direction(t, legs: legs, shoulder: arm.shoulder)
            bar.simdOrientation = simd_quatf(from: [0, 1, 0], to: axis)
        }
    }
}
