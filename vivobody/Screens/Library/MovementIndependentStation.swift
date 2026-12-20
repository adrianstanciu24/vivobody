import SceneKit

struct MovementIndependentStation: MovementRecipe {
    let movement: Demonstration

    var camera: (target: Point3, height: Float, width: Float, elevation: Float, angle: Double) {
        switch movement {
        case .gluteLever: ([0, 0.95, 0.21], 1.12, 0.92, 0.11, 1.97)
        case .singleSled: ([0, 0.77, 0.12], 0.97, 1.09, 0.28, 1.18)
        case .machineTwist: ([0, 0.77, 0.12], 0.93, 0.84, 0.42, 0.46)
        case .soloMachinePull: ([0, 0.94, 0.10], 1.09, 0.81, 0.16, 2.53)
        default: ([0, 0.94, 0.08], 1.08, 0.82, 0.11, 0.58)
        }
    }

    private var press: Bool {
        movement == .soloMachinePress
    }

    func legs(_ j: MovementJoints, _ t: Float, other: Bool) -> MovementJoints.Legs {
        if movement == .gluteLever {
            let hip = Point3(j.hip.x, 1.004, 0)
            if other {
                return j.supportedLeg(hip, foot: [0.14, 0.146, 0], pitch: 0)
            }
            let angle = .pi / 2 * (1 - t)
            let knee = hip + Point3(0, -cos(angle), sin(angle)) * simd_distance(j.hip, j.knee)
            let calf = angle - 0.26
            let ankle = knee + Point3(0, -cos(calf), sin(calf)) * simd_distance(j.knee, j.ankle)
            return .init(hip: hip, knee: knee, ankle: ankle, trunk: simd_quatf(angle: 0, axis: [1, 0, 0]), footPitch: -calf)
        }
        if movement == .singleSled {
            if other {
                return j.supportedLeg([j.hip.x, 0.57, 0], foot: [0.205, j.ankle.y, 0.48], pitch: movement.stationPitch)
            }
            return j.machineLeg(.inclineLegPress, t)
        }
        var pose = j.supportedLeg([j.hip.x, 0.55, 0], foot: [0.156, j.ankle.y, 0.46], pitch: 0)
        if movement == .machineTwist {
            pose.spinePivot = [-j.hip.x, 0.15, 0]
            pose.chestRotation = simd_quatf(angle: 0.74 * (1 - 2 * t), axis: [0, 1, 0])
        }
        return pose
    }

    func arm(_ j: MovementJoints, _ t: Float, legs: MovementJoints.Legs, other: Bool) -> MovementJoints.Arm {
        let mirror = Point3(other ? -1 : 1, 1, 1)
        let origin = legs.torsoPoint(j.shoulder * mirror - j.hip) * mirror
        switch movement {
        case .singleSled:
            return j.arm(.inclineLegPress, 0, legs: legs)
        case .gluteLever:
            return j.anchoredArm(origin, [0.285, 1.37, 0.31], pole: [0.76, -1, -0.34], palm: [-1, 0, 0])
        case .machineTwist:
            let wrist = origin + legs.chest.act(Point3(0.044, 0, 0.269) * mirror) * mirror
            return j.anchoredArm(origin, wrist, pole: [0.25, -1, 0], palm: legs.chest.act([-mirror.x, 0, 0]) * mirror)
        default:
            if other {
                return j.anchoredArm(origin, [0.19, 0.681, 0.22], pole: [0.59, -1, -0.5], palm: [0, -1, 0])
            }
            if press {
                return j.arm(.machineOverhead, t, legs: legs)
            }
            let start = simd_normalize(Point3(0.082, 0.50, 0.101)) * j.armLength
            let end = Point3(0.09, -0.061, 0.171)
            let path = simd_mix(start, end, Point3(repeating: t)) + Point3(0.137, 0, 0.035) * sin(.pi * t)
            return j.anchoredArm(origin, origin + path, pole: [0.29, -1, -0.48], palm: [-1, 0, 0])
        }
    }

    func openHand(other: Bool) -> Bool {
        other && (press || movement == .soloMachinePull)
    }

    func fingers(_ forearm: Point3, other: Bool) -> Point3 {
        switch movement {
        case .singleSled: [0, -1, 0]
        case .gluteLever: [0, 0, 1]
        case .machineTwist: [0, 1, 0]
        default: other ? forearm : [0, 1, 0]
        }
    }

    func install(_ root: SCNNode, grips: [SCNNode]) -> MovementDrive {
        if movement == .singleSled {
            return { _, _, _ in }
        }
        if movement == .gluteLever {
            return gluteStation(root, grips)
        }
        root.block(.padding, [0.42, 0.077, 0.376], [0, 0.402, 0.061], bevel: 0.029)
        root.block(.steel, [0.12, 0.38, 0.15], [0, 0.19, 0.043])
        root.block(.steel, [0.81, 0.05, 0.089], [0, 0.025, -0.21])
        root.block(.steel, [0.078, 0.05, 0.68], [0, 0.025, 0.09])
        if movement == .machineTwist {
            return twistStation(root)
        }
        if press {
            root.block(.padding, [0.34, 0.65, 0.07], [0, 0.79, -0.163], bevel: 0.023)
            root.block(.steel, [0.06, 1.03, 0.05], [0, 0.52, -0.212])
        } else {
            root.round(.padding, 0.056, 0.48, at: [0, 0.675, 0.315]).eulerAngles.z = .pi / 2
            root.block(.steel, [0.043, 0.67, 0.042], [0, 0.335, 0.315])
        }
        let pivot = Point3(0.503, press ? 0.75 : 1.83, press ? -0.20 : 0.43)
        for sign: Float in press ? [-1, 1] : [1] {
            let post = pivot * Point3(sign, 1, 1)
            root.block(.steel, [0.061, pivot.y, 0.059], post * Point3(1, 0.5, 1))
            root.block(.steel, [1.08, 0.05, 0.08], [0, 0.025, pivot.z])
            root.round(.nickel, 0.061, 0.077, at: post).eulerAngles.z = .pi / 2
            if sign < 0 {
                root.block(.steel, [0.04, 1, 0.04], .zero).span(post, [-0.53, 1.154, 0.031])
                root.round(.rubber, 0.018, 0.17, at: [-0.53, 1.154, 0.031]).eulerAngles.x = .pi / 2
            }
        }
        let handle = grips[0]
        root.addChildNode(handle)
        handle.round(.rubber, 0.017, 0.18)
        let outer = root.round(.steel, 0.033, 1)
        let inner = root.round(.nickel, 0.022, 1)
        let cross = root.round(.steel, 0.018, 1)
        return { _, _, _ in
            let end = handle.simdPosition + Point3(0, 0, self.press ? -0.086 : 0.086)
            let joint = Point3(pivot.x, end.y, end.z)
            let sleeve = pivot + simd_normalize(joint - pivot) * 0.23
            outer.span(pivot, sleeve)
            inner.span(sleeve, joint)
            cross.span(joint, end)
        }
    }

    private func twistStation(_ root: SCNNode) -> MovementDrive {
        root.block(.steel, [0.056, 0.18, 0.057], [0, 0.09, 0.552])
        root.block(.steel, [0.06, 0.05, 0.21], [0, 0.025, 0.48])
        root.round(.padding, 0.044, 0.49, at: [0, 0.15, 0.552]).eulerAngles.z = .pi / 2
        let yoke = SCNNode()
        root.addChildNode(yoke)
        yoke.round(.steel, 0.252, 0.044, at: [0, 0.321, 0])
        yoke.block(.steel, [0.065, 0.75, 0.05], [0, 0.687, -0.242])
        yoke.block(.steel, [0.61, 0.049, 0.054], [0, 1.061, -0.242])
        for side: Float in [-1, 1] {
            yoke.block(.padding, [0.16, 0.187, 0.085], [side * 0.167, 1.042, -0.188], bevel: 0.024)
            yoke.block(.steel, [0.033, 1, 0.04], .zero).span([side * 0.292, 1.061, -0.242], [side * 0.292, 1.137, 0.298])
            yoke.round(.nickel, 0.016, 0.111, at: [side * 0.244, 1.137, 0.298]).eulerAngles.z = .pi / 2
            yoke.round(.rubber, 0.017, 0.181, at: [side * 0.193, 1.137, 0.207]).eulerAngles.x = .pi / 2
        }
        return { legs, _, _ in yoke.simdOrientation = legs.chest }
    }

    private func gluteStation(_ root: SCNNode, _ grips: [SCNNode]) -> MovementDrive {
        root.block(.rubber, [0.31, 0.078, 0.52], [-0.166, 0.039, 0])
        root.block(.padding, [0.36, 0.309, 0.075], [0, 1.222, 0.146], bevel: 0.022)
        root.block(.steel, [0.845, 0.057, 0.124], [0, 0.029, 0.12])
        root.block(.steel, [0.062, 1.38, 0.072], [-0.329, 0.69, 0.338])
        root.block(.steel, [0.06, 0.054, 0.64], [-0.329, 0.027, 0.212])
        root.block(.steel, [0.67, 0.045, 0.053], [0, 1.37, 0.32])
        root.block(.steel, [0.06, 1, 0.05], .zero).span([0, 1.37, 0.32], [0, 1.21, 0.192])
        for grip in grips {
            root.addChildNode(grip)
            grip.round(.rubber, 0.017, 0.163)
        }
        let pivot = Point3(0.342, 1.004, 0)
        root.block(.steel, [0.062, 1.01, 0.061], [pivot.x, 0.505, 0])
        root.block(.steel, [0.069, 0.055, 0.51], [pivot.x, 0.028, 0])
        root.round(.nickel, 0.072, 0.065, at: pivot).eulerAngles.z = .pi / 2
        let lever = root.block(.steel, [0.048, 1, 0.048], .zero)
        let roller = root.round(.padding, 0.066, 0.225)
        let pin = root.round(.nickel, 0.02, 1)
        roller.eulerAngles.z = .pi / 2
        return { legs, _, _ in
            let calf = simd_normalize(legs.ankle - legs.knee)
            let center = legs.knee + calf * 0.212 + Point3(0, -calf.z, calf.y) * 0.112
            let joint = Point3(pivot.x, center.y, center.z)
            roller.simdPosition = center
            lever.span(pivot, joint)
            pin.span(center, joint)
        }
    }
}
