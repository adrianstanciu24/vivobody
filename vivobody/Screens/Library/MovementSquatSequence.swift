import SceneKit

struct MovementSquatSequence: MovementRecipe {
    let movement: Demonstration

    var camera: (target: Point3, height: Float, width: Float, elevation: Float, angle: Double) {
        switch movement {
        case .gobletPress: ([0, 1.05, 0.05], 1.21, 0.65, 0.08, 0.93)
        case .trxSingleSquat: ([0, 0.98, 0.24], 1.14, 0.87, 0.10, 1.10)
        default: ([0, 0.87, -0.18], 1.04, 0.84, 0.13, 0.74)
        }
    }

    func legs(_ j: MovementJoints, _ t: Float, other: Bool) -> MovementJoints.Legs {
        if movement == .gobletPress {
            return j.legs(.goblet, max(0, t))
        }
        if movement == .prisonerReach {
            return j.stance(width: 0.21, shin: 21, thigh: -90, depth: min(1, t * 2), lean: 0.24)
        }
        let stance = j.stance(width: 0.07, shin: 31, thigh: -86, depth: t, lean: 0.38)
        guard other else { return stance }
        let angle = 0.48 + 1.04 * t
        let line = Point3(0, -cos(angle), sin(angle))
        let knee = stance.hip + line * simd_distance(j.hip, j.knee)
        return .init(hip: stance.hip, knee: knee, ankle: knee + line * simd_distance(j.knee, j.ankle),
                     trunk: stance.trunk, footPitch: -angle)
    }

    func arm(_ j: MovementJoints, _ t: Float, legs: MovementJoints.Legs, other _: Bool) -> MovementJoints.Arm {
        if movement == .trxSingleSquat {
            return j.suspensionArm(.trxSquat, t, legs: legs)
        }
        let origin = legs.torsoPoint(j.shoulder - j.hip)
        if movement == .gobletPress {
            let rest = j.arm(.goblet, 0, legs: legs)
            guard t < 0 else { return rest }
            let top = origin + simd_normalize(Point3(-0.097, 0.50, 0.10)) * j.armLength
            let wrist = simd_mix(rest.wrist, top, Point3(repeating: -t)) + Point3(0, 0, -0.11 * sin(.pi * t))
            return j.anchoredArm(origin, wrist, pole: [0.67, -1, 0.43], palm: [-1, 0, 0])
        }
        let reach = max(0, t * 2 - 1)
        let behind = legs.chest.act(Point3(-0.114, 0.147, -0.093))
        let high = simd_normalize(Point3(0.54, 1, 0.13)) * j.armLength
        let wrist = origin + simd_mix(behind, high, Point3(repeating: reach))
        return j.anchoredArm(origin, wrist, pole: [1, 0, 0.35], palm: [-reach, 0, 1 - reach])
    }

    func fingers(_ forearm: Point3, other _: Bool) -> Point3 {
        switch movement {
        case .gobletPress: [0, 1, 0]
        case .trxSingleSquat: [0, 0, 1]
        default: forearm
        }
    }

    func openHand(other _: Bool) -> Bool {
        movement == .prisonerReach
    }

    func install(_ root: SCNNode, grips _: [SCNNode]) -> MovementDrive {
        let seat = SCNNode()
        root.addChildNode(seat)
        seat.block(.padding, [0.72, 0.066, 0.36], [0, -0.033, -0.08], bevel: 0.023)
        let legs = [-0.26, 0.26].map { _ in root.block(.steel, [0.055, 1, 0.055], .zero) }
        return { stance, _, _ in
            // The seat height is fixed by the bottom of the shin arc, not the moving pelvis.
            let shin = simd_distance(stance.ankle, stance.knee)
            let height = stance.ankle.y + shin * cos(21 * Float.pi / 180) - 0.105
            seat.simdPosition = [0, height, -0.37]
            for (index, leg) in legs.enumerated() {
                leg.simdPosition = [index == 0 ? -0.26 : 0.26, (height - 0.06) / 2, -0.45]
                leg.simdScale.y = height - 0.06
            }
        }
    }
}
