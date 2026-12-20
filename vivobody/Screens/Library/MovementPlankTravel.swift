import SceneKit

struct MovementPlankTravel: MovementRecipe {
    let movement: Demonstration

    var camera: (target: Point3, height: Float, width: Float, elevation: Float, angle: Double) {
        switch movement {
        case .plankTurn: ([0, 0.67, -0.04], 0.87, 1.00, 0.24, 0.88)
        case .plankWalk: ([0, 0.37, -0.04], 0.70, 1.04, 0.57, 0.40)
        case .hipDrop: ([0, 0.29, -0.02], 0.58, 1.07, 0.32, 2.36)
        case .trxClimber: ([0, 0.57, -0.05], 0.78, 1.04, 0.21, 1.18)
        case .plankDrag: ([0, 0.34, -0.03], 0.67, 1.01, 0.15, 0.55)
        default: ([0, 0.35, -0.07], 0.64, 1.02, 0.19, 1.11)
        }
    }

    private let step: Float = 0.237
    private let slide: Float = 0.145

    func legs(_ j: MovementJoints, _ t: Float, other: Bool) -> MovementJoints.Legs {
        let sign: Float = other ? -1 : 1
        let thigh = simd_distance(j.hip, j.knee)
        let shin = simd_distance(j.knee, j.ankle)
        if movement == .trxClimber {
            let base = j.legs(.trxTuck, 0)
            let foot = j.legs(.trxTuck, max(0, t * sign)).ankle
            let knee = j.bend(base.hip, foot, lengths: (thigh, shin), pole: [0, -1, 0])
            return .init(hip: base.hip, knee: knee, ankle: foot, trunk: base.trunk, footPitch: base.footPitch)
        }
        if movement == .hipDrop || movement == .plankTurn {
            return rotated(j, t, sign: sign)
        }
        let base = j.legs(.highPlank, 0)
        switch movement {
        case .kneeTouch:
            let reach = max(0, -sign * t)
            let start = base.hip - base.knee
            let angle = atan2(start.z, start.y) - 2.79 * reach
            // Sweep outside the torso while the thigh passes vertical so the knee clears the floor.
            let swing = sin(.pi * reach)
            let lateral = 0.817 * swing
            let run = sqrt(1 - lateral * lateral)
            let knee = base.hip + Point3(lateral, -run * cos(angle), -run * sin(angle)) * thigh
            let calf = simd_normalize(simd_mix(base.ankle - base.knee, Point3(0, 0.14, -0.38), Point3(repeating: reach))
                + Point3(-0.19, 0.084, 0) * swing)
            return .init(hip: base.hip, knee: knee, ankle: knee + calf * shin, trunk: base.trunk, footPitch: 1.45 + reach + 0.82 * swing)
        case .plankWalk:
            let phase = t.truncatingRemainder(dividingBy: 1)
            let direction: Float = t < 1 ? sign : -sign
            let move = direction > 0 ? j.smooth(phase, 0, 0.30) : j.smooth(phase, 0.56, 1)
            let shift = direction * step * (j.smooth(phase, 0, 1) - 0.5)
            let hip = base.hip + Point3(shift, -0.015 * sin(.pi * phase), 0)
            let foot = Point3(0.153 + direction * step * (move - 0.5), 0.216 + 0.057 * sin(.pi * move), base.ankle.z)
            let knee = j.bend(hip, foot, lengths: (thigh, shin), pole: [0, -1, 0])
            return .init(hip: hip, knee: knee, ankle: foot, trunk: base.trunk, footPitch: base.footPitch)
        default:
            return base
        }
    }

    private func rotated(_ j: MovementJoints, _ t: Float, sign: Float) -> MovementJoints.Legs {
        let drop = movement == .hipDrop
        let base = j.legs(drop ? .lowPlank : .highPlank, 0)
        let mirror = Point3(sign, 1, 1)
        let roll = (drop ? -1.09 : 1.43) * t
        let turn = simd_quatf(angle: roll, axis: [0, 1, 0])
        let pitch = simd_quatf(angle: drop ? 0 : -0.124 * abs(t), axis: [1, 0, 0])
        let rotation = pitch * base.trunk * turn
        let pivot = Point3(-j.hip.x, 0.14, 0)
        let hip: Point3
        if drop {
            hip = base.torsoPoint(pivot) + rotation.act(j.hip * mirror - j.hip - pivot)
        } else {
            // The planted shoulder is the pivot. Raise the chest as the free shoulder opens.
            let support = j.shoulder * Point3(t < 0 ? 1 : -1, 1, 1)
            let origin = base.torsoPoint(support - j.hip)
            hip = origin + rotation.act(j.hip * mirror - support)
        }
        let pivotFoot = simd_quatf(angle: roll * 0.74, axis: [0, 0, 1])
        let foot = base.ankle + (pivotFoot.act([0, 0.176, 0]) - Point3(0, 0.176, 0)) * mirror
        let joint = j.bend(hip * mirror, foot, lengths: (simd_distance(j.hip, j.knee), simd_distance(j.knee, j.ankle)), pole: [0, -1, 0])
        return .init(hip: hip * mirror, knee: joint, ankle: foot, trunk: rotation,
                     footPitch: base.footPitch, footRoll: sign * roll * 0.74,
                     spinePivot: pivot, chestRotation: drop ? base.trunk : nil)
    }

    func arm(_ j: MovementJoints, _ t: Float, legs: MovementJoints.Legs, other: Bool) -> MovementJoints.Arm {
        let sign: Float = other ? -1 : 1
        let mirror = Point3(sign, 1, 1)
        let shoulder = legs.torsoPoint(j.shoulder * mirror - j.hip) * mirror
        let planted = Point3(j.shoulder.x, 0.027, shoulder.z)
        let down = Point3(0, -1, 0)
        let phase = t.truncatingRemainder(dividingBy: 1)
        let lead = (t < 1) != other
        let target: Point3
        switch movement {
        case .hipDrop:
            return j.arm(.lowPlank, 0, legs: j.legs(.lowPlank, 0))
        case .plankTurn:
            let angle = max(0, sign * t) * .pi
            let axis = Point3(sin(angle), -cos(angle), 0)
            return .init(shoulder: shoulder, elbow: shoulder + axis * simd_distance(j.shoulder, j.elbow),
                         wrist: shoulder + axis * j.armLength, palm: [sin(angle), -cos(angle), sin(angle * 0.5)])
        case .plankWalk:
            let move = lead ? j.smooth(phase, 0.56, 1) : j.smooth(phase, 0.26, 0.56)
            let x = j.shoulder.x + (lead ? step : -step) * (move - 0.5)
            target = Point3(x, 0.027 + 0.064 * sin(.pi * move), shoulder.z)
        case .plankDrag where lead:
            let reach = j.smooth(phase, 0, 0.40) - j.smooth(phase, 0.79, 1)
            let x = slide * (2 * j.smooth(phase, 0.40, 0.79) - 1)
            let handle = Point3(x, 0.253, shoulder.z - 0.205)
            target = simd_mix(planted, handle, Point3(repeating: reach)) + Point3(0, 0.064 * sin(.pi * reach), 0)
        case .kneeTouch where sign * t > 0:
            let knee = self.legs(j, t, other: !other).knee * Point3(-1, 1, 1)
            let end = Point3(-j.hip.x + 0.026, knee.y + 0.07, max(knee.z - 0.043, shoulder.z - 0.23))
            target = simd_mix(planted, end, Point3(repeating: abs(t))) + Point3(0, 0.135 * sin(.pi * abs(t)), 0)
        default:
            return j.arm(.highPlank, 0, legs: legs)
        }
        return j.anchoredArm(shoulder, target, pole: [0.55, 0, -1], palm: down)
    }

    func fingers(_ forearm: Point3, other _: Bool) -> Point3 {
        movement == .plankTurn ? simd_normalize(Point3(0.6 * forearm.x, max(0, forearm.y), 1 - max(0, forearm.y))) : [0, 0, 1]
    }

    func openHand(other _: Bool) -> Bool {
        true
    }

    func install(_ root: SCNNode, grips _: [SCNNode]) -> MovementDrive {
        guard movement == .plankDrag else { return { _, _, _ in } }
        let weight = SCNNode()
        root.addChildNode(weight)
        weight.round(.rubber, 0.109, 0.095, at: [0, 0.048, 0], bevel: 0.012)
        weight.round(.steel, 0.075, 0.031, at: [0, 0.105, 0])
        weight.round(.nickel, 0.017, 0.145, at: [0, 0.221, 0]).eulerAngles.z = .pi / 2
        for x: Float in [-0.065, 0.065] {
            weight.round(.steel, 0.014, 0.12, at: [x, 0.165, 0])
        }
        return { _, arm, t in
            let phase = t.truncatingRemainder(dividingBy: 1)
            let s = simd_clamp((phase - 0.40) / 0.39, 0, 1)
            let x = self.slide * (2 * s * s * (3 - 2 * s) - 1)
            weight.simdPosition = [t < 1 ? x : -x, 0, arm.shoulder.z - 0.127]
        }
    }
}
