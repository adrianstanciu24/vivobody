import SceneKit

struct MovementFloorRotation: MovementRecipe {
    let movement: Demonstration

    var camera: (target: Point3, height: Float, width: Float, elevation: Float, angle: Double) {
        switch movement {
        case .bicycle: ([0, 0.36, -0.01], 0.66, 1.01, 0.46, 1.18)
        case .sideExternal: ([0, 0.65, 0.05], 0.72, 1.07, 0.43, -0.36)
        default: ([0, 0.34, 0.04], 0.61, 1.10, 0.22, 0.25)
        }
    }

    func legs(_ j: MovementJoints, _ t: Float, other: Bool) -> MovementJoints.Legs {
        let sign: Float = other ? -1 : 1
        if movement == .bicycle {
            let thigh = simd_distance(j.hip, j.knee)
            let shin = simd_distance(j.knee, j.ankle)
            let hip = Point3(j.hip.x, 0.125, 0)
            let extend = max(0, t * sign)
            let draw = max(0, -t * sign)
            let angle = 1.51 * extend - 0.63 * draw
            let knee = hip + Point3(0, cos(angle), sin(angle)) * thigh
            let lower = 0.045 * extend + 0.74 * draw
            let ankle = knee + Point3(0, -sin(lower), cos(lower)) * shin
            let flat = simd_quatf(angle: -.pi / 2, axis: [1, 0, 0])
            let curl = simd_quatf(angle: 0.72 * abs(t), axis: [1, 0, 0])
            let turn = simd_quatf(angle: -0.68 * t, axis: [0, 1, 0])
            return .init(hip: hip, knee: knee, ankle: ankle, trunk: flat, footPitch: -.pi / 2 + lower,
                         spinePivot: [-j.hip.x, 0.14, 0], chestRotation: flat * curl * turn)
        }
        let hip = Point3(j.hip.x, 0, 0)
        let crossed = movement == .sideLift && !other
        let slope: Float = movement == .sideExternal ? (other ? 0.077 : -0.20) : (crossed ? -0.275 : 0.015)
        let direction = simd_normalize(Point3(slope, -1, crossed ? 0.31 : 0))
        let knee = hip + direction * simd_distance(j.hip, j.knee)
        let ankle = knee + direction * simd_distance(j.knee, j.ankle)
        let bend = simd_quatf(angle: -.pi / 6 * t, axis: [0, 0, 1])
        return .init(hip: hip, knee: knee, ankle: ankle, trunk: simd_quatf(angle: 0, axis: [1, 0, 0]),
                     spinePivot: [-j.hip.x, 0.14, 0], chestRotation: movement == .sideLift ? bend : nil)
    }

    func arm(_ j: MovementJoints, _ t: Float, legs: MovementJoints.Legs, other: Bool) -> MovementJoints.Arm {
        let mirror = Point3(other ? -1 : 1, 1, 1)
        let origin = legs.torsoPoint(j.shoulder * mirror - j.hip) * mirror
        switch movement {
        case .bicycle:
            let wrist = origin + legs.chest.act(Point3(-0.092, 0.15, -0.074) * mirror) * mirror
            let pole = legs.chest.act(Point3(1, 0, 0.50) * mirror) * mirror
            return j.anchoredArm(origin, wrist, pole: pole, palm: legs.chest.act([0, 0, 1]) * mirror)
        case .sideLift:
            let wrist = origin + legs.chest.act(Point3(-0.26, -0.10, 0.203) * mirror) * mirror
            let pole = legs.chest.act([0, -1, 0.38]) * mirror
            return j.anchoredArm(origin, wrist, pole: pole, palm: [0, 0, -1])
        default:
            if other {
                return j.anchoredArm(origin, [0.17, 0.809, 0.13], pole: [0, 1, 0], palm: [-1, 0, 0])
            }
            let elbow = origin + Point3(0, -simd_distance(j.shoulder, j.elbow), 0)
            let angle = t * .pi / 2
            let wrist = elbow + Point3(sin(angle), 0, cos(angle)) * simd_distance(j.elbow, j.wrist)
            return .init(shoulder: origin, elbow: elbow, wrist: wrist, palm: [-cos(angle), 0, sin(angle)])
        }
    }

    func openHand(other: Bool) -> Bool {
        movement != .sideExternal || other
    }

    func install(_ root: SCNNode, grips: [SCNNode]) -> MovementDrive {
        guard movement != .bicycle else { return { _, _, _ in } }
        let bench = movement == .sideExternal
        let body = root.childNode(withName: "bodyPivot", recursively: false)
        body?.simdOrientation = simd_quatf(angle: .pi / 2, axis: [0, 0, 1])
        body?.simdPosition = [0, bench ? 0.657 : 0.202, 0]
        if bench {
            root.block(.padding, [2.03, 0.074, 0.49], [0, 0.39, 0], bevel: 0.028)
            for x: Float in [-0.73, 0.73] {
                root.block(.steel, [0.078, 0.36, 0.32], [x, 0.18, 0])
            }
            root.round(.nickel, 0.036, 0.19, at: [-0.27, 0.782, -0.033], bevel: 0.009).eulerAngles.z = .pi / 2
            // The side-lying grip is in the rolled skeleton's coordinates.
            body?.addChildNode(grips[0])
            grips[0].addChildNode(MovementEquipment.dumbbell())
        } else {
            root.block(.padding, [2.05, 0.017, 0.90], [0, 0, 0.14])
            root.block(.steel, [0.20, 0.035, 0.32], [0.80, 0.019, 0.31])
            root.round(.rubber, 0.045, 0.25, at: [0.80, 0.16, 0.31]).eulerAngles.x = .pi / 2
            for z: Float in [0.185, 0.435] {
                root.block(.nickel, [0.028, 0.16, 0.022], [0.80, 0.08, z])
            }
        }
        return { _, _, _ in }
    }
}
