//
//  MovementTrunkStation.swift
//  vivobody
//

import SceneKit

struct MovementTrunkStation: MovementRecipe {
    let movement: Demonstration

    var camera: (target: Point3, height: Float, width: Float, elevation: Float, angle: Double) {
        switch movement {
        case .romanChair: ([0, 0.76, 0.07], 0.90, 0.96, 0.14, 1.22)
        case .machineBridge: ([0, 0.46, -0.05], 0.75, 0.97, 0.30, 1.17)
        case .machinePullover: ([0, 0.78, -0.08], 0.94, 1.06, 0.14, 0.94)
        default: ([0, 0.71, 0.05], 0.85, 0.87, 0.12, 1.18)
        }
    }

    private var chairAnkle: Point3 { [0.109, 0.24, -0.58] }
    private var bridgeAxle: Point3 { [0, 0.432, -0.42] }
    private var handle: Point3 { [0.31, 0.72, 0.338] }

    private func rotation(_ angle: Float) -> simd_quatf {
        simd_quatf(angle: angle, axis: [1, 0, 0])
    }

    private func sweep(_ t: Float) -> Float {
        -0.26 + 2.46 * t
    }

    func legs(_ j: MovementJoints, _ t: Float, other: Bool) -> MovementJoints.Legs {
        switch movement {
        case .romanChair:
            let up = rotation(.pi / 4).act([0, 1, 0])
            let knee = chairAnkle + up * simd_distance(j.knee, j.ankle)
            let hip = knee + up * simd_distance(j.hip, j.knee)
            return .init(hip: hip, knee: knee, ankle: chairAnkle,
                         trunk: rotation(.pi / 4 + .pi / 2 * t), footPitch: .pi / 4)
        case .machineBridge:
            let pitch = -0.82 - (.pi / 2 - 0.82) * t
            let hip = bridgeAxle + Point3(j.hip.x, 0, 0) - rotation(pitch).act([0, 0.43, -0.135])
            let foot = Point3(0.15, 0.16, 0.47)
            let lengths = (simd_distance(j.hip, j.knee), simd_distance(j.knee, j.ankle))
            let knee = j.bend(hip, foot, lengths: lengths, pole: [0.06, 1, 0])
            return .init(hip: hip, knee: knee, ankle: foot, trunk: rotation(pitch))
        case .machinePullover:
            return j.supportedLeg([j.hip.x, 0.54, 0], foot: [0.17, j.ankle.y, 0.51], pitch: -.pi / 6)
        default:
            let isolated = movement == .medxBack
            let pelvis: Float = isolated ? 0 : 0.32 * (1 - t)
            let chest = isolated ? 0.4 * Float.pi * (1 - t) : pelvis + 0.32 * (1 - t)
            var pose = j.supportedLeg([j.hip.x, 0.54, 0], foot: [0.145, 0.134, isolated ? 0.46 : 0.58], pitch: pelvis)
            pose.spinePivot = [0, movement.spineHeight ?? 0, -0.05]
            pose.chestRotation = rotation(chest)
            return pose
        }
    }

    func openHand(other: Bool) -> Bool {
        movement == .machineBridge
    }

    func fingers(_ forearm: Point3, other: Bool) -> Point3 {
        movement == .medxBack || movement == .insigniaBack ? [0, 0, 1] : forearm
    }

    func arm(_ j: MovementJoints, _ t: Float, legs: MovementJoints.Legs, other: Bool) -> MovementJoints.Arm {
        let shoulder = legs.torsoPoint(j.shoulder - j.hip)
        switch movement {
        case .machinePullover:
            let turn = rotation(sweep(t))
            let reach = simd_distance(j.shoulder, j.elbow)
            let elbow = shoulder + turn.act([0.063, sqrt(reach * reach - 0.063 * 0.063), 0])
            let wrist = elbow + turn.act([0, 0, -simd_distance(j.elbow, j.wrist)])
            return .init(shoulder: shoulder, elbow: elbow, wrist: wrist, palm: turn.act([0, 1, 0]))
        case .machineBridge:
            let wrist = legs.torsoPoint([-j.hip.x - 0.025, other ? 0.40 : 0.475, other ? 0.135 : 0.19])
            return j.anchoredArm(shoulder, wrist, pole: legs.chest.act([0.55, -1, 0.55]),
                                 palm: legs.chest.act([0, 0, -1]))
        case .romanChair:
            let wrist = legs.torsoPoint([0.21 - j.hip.x, 0.39, 0.115])
            return j.anchoredArm(shoulder, wrist, pole: legs.chest.act([0.38, -1, 0.87]), palm: [-1, 0, 0])
        default:
            return j.anchoredArm(shoulder, handle + Point3(0, 0.03, -0.078),
                                 pole: [0.32, -0.47, -1], palm: [0, -1, 0])
        }
    }

    func install(_ root: SCNNode, grips: [SCNNode]) -> MovementDrive {
        let frame = SCNNode()
        let drive: MovementDrive
        switch movement {
        case .romanChair: drive = romanChair(frame, root)
        case .machinePullover: drive = pullover(frame, root)
        case .machineBridge: drive = bridge(frame, root)
        default: drive = extensionSeat(frame, root)
        }
        root.addChildNode(frame.flattenedClone())
        return drive
    }

    private func romanChair(_ frame: SCNNode, _ root: SCNNode) -> MovementDrive {
        frame.block(.steel, [0.075, 0.06, 1.13], [0, 0.034, -0.16])
        for z: Float in [-0.70, 0.38] {
            frame.block(.steel, [0.65, 0.068, 0.085], [0, 0.034, z])
        }
        let rail = SCNNode()
        rail.simdPosition = [0, chairAnkle.y, chairAnkle.z]
        rail.simdOrientation = rotation(.pi / 4)
        // Keep the inclined rail outside the flattened base so its local axes survive batching.
        root.addChildNode(rail)
        rail.block(.rubber, [0.49, 0.038, 0.31], [0, -0.077, 0.077])
        rail.block(.steel, [0.074, 0.755, 0.074], [0, 0.312, 0.224])
        rail.block(.steel, [0.41, 0.084, 0.052], [0, 0.60, 0.202])
        rail.block(.steel, [0.045, 0.05, 0.37], [0, 0.104, 0.048])
        rail.round(.nickel, 0.019, 0.46, at: [0, 0.104, -0.12]).eulerAngles.z = .pi / 2
        for sign: Float in [-1, 1] {
            rail.round(.padding, 0.064, 0.18, at: [sign * 0.125, 0.104, -0.12]).eulerAngles.z = .pi / 2
            rail.block(.padding, [0.20, 0.265, 0.102], [sign * 0.112, 0.602, 0.134], bevel: 0.035)
        }
        frame.round(.steel, 0.034, 1).span([0, 0.05, 0.30], [0, 0.50, 0.003])
        let plate = SCNNode()
        plate.round(.rubber, 0.15, 0.042, bevel: 0.005)
        plate.round(.steel, 0.11, 0.045)
        plate.round(.nickel, 0.042, 0.052)
        plate.round(.rubber, 0.023, 0.053)
        root.addChildNode(plate)
        return { pose, _, _ in
            plate.simdPosition = pose.torsoPoint([-pose.hip.x, 0.426, 0.145])
            plate.simdOrientation = pose.chest * rotation(.pi / 2)
        }
    }

    private func stack(_ frame: SCNNode, _ root: SCNNode, at base: Point3) -> SCNNode {
        frame.block(.steel, [0.30, 0.06, 0.195], base + Point3(0, 0.03, 0))
        frame.block(.steel, [0.29, 0.05, 0.155], base + Point3(0, 0.76, 0))
        for sign: Float in [-1, 1] {
            frame.round(.nickel, 0.011, 0.70, at: base + Point3(sign * 0.071, 0.40, 0))
            frame.block(.steel, [0.033, 0.71, 0.10], base + Point3(sign * 0.13, 0.40, 0))
        }
        let load = SCNNode()
        frame.round(.nickel, 0.008, 0.295, at: base + Point3(0, 0.59, 0))
        for i in 0 ..< 12 {
            let y = 0.076 + Float(i) * 0.034
            let mount = i < 7 ? frame : load
            mount.block(.rubber, [0.223, 0.031, 0.13], base + Point3(0, y, 0), bevel: 0.005)
            mount.round(.nickel, 0.005, 0.133, at: base + Point3(0, y, 0)).eulerAngles.x = .pi / 2
        }
        load.round(.nickel, 0.011, 0.04, at: base + Point3(0, 0.314, 0.079)).eulerAngles.x = .pi / 2
        root.addChildNode(load)
        return load
    }

    private func extensionSeat(_ frame: SCNNode, _ root: SCNNode) -> MovementDrive {
        let isolated = movement == .medxBack
        frame.addChildNode(MovementEquipment.seat(.overheadExtension))
        frame.block(.steel, [0.115, 0.058, 1.20], [0, 0.032, 0.04])
        frame.block(.rubber, [0.52, 0.045, 0.46], [0, 0.0535, 0.61])
        frame.block(.steel, [0.82, 0.06, 0.09], [0, 0.03, handle.z])
        for sign: Float in [-1, 1] {
            let grip = handle * Point3(sign, 1, 1)
            frame.round(.rubber, 0.018, 0.168, at: grip).eulerAngles.z = .pi / 2
            frame.block(.steel, [0.038, grip.y, 0.046], [sign * 0.397, grip.y / 2, grip.z])
        }
        frame.block(.steel, [0.065, 0.53, 0.062], [0, 0.31, -0.204])
        if isolated {
            frame.round(.padding, 0.068, 0.36, at: [0, 0.58, -0.20]).eulerAngles.z = .pi / 2
            frame.block(.padding, [0.42, 0.062, 0.118], [0, 0.655, 0.167], bevel: 0.022)
            frame.round(.padding, 0.047, 0.44, at: [0, 0.652, 0.378]).eulerAngles.z = .pi / 2
            for x: Float in [-0.226, 0.226] {
                frame.block(.steel, [0.03, 0.034, 0.25], [x, 0.652, 0.265])
                frame.block(.nickel, [0.03, 0.316, 0.034], [x, 0.50, 0.167])
            }
            frame.block(.steel, [0.48, 0.04, 0.07], [0, 0.34, 0.167])
        } else {
            frame.block(.padding, [0.32, 0.216, 0.081], [0, 0.594, -0.165], bevel: 0.035)
        }
        let load = stack(frame, root, at: [0, 0, -0.51])
        let bearing = Point3(0, 0.795, -0.51)
        frame.round(.nickel, 0.041, 0.13, at: bearing).eulerAngles.z = .pi / 2
        let link = root.round(.steel, 0.026, 1)
        let pad = SCNNode()
        if isolated {
            pad.block(.padding, [0.328, 0.206, 0.087], [0, 0, 0.022], bevel: 0.032)
            pad.block(.steel, [0.21, 0.145, 0.036], [0, 0, -0.032])
        } else {
            pad.round(.padding, 0.071, 0.37).eulerAngles.z = .pi / 2
            pad.round(.nickel, 0.027, 0.39).eulerAngles.z = .pi / 2
        }
        root.addChildNode(pad)
        return { pose, _, t in
            pad.simdPosition = pose.torsoPoint([-pose.hip.x, 0.416, -0.207])
            pad.simdOrientation = pose.chest
            link.span(bearing, pad.simdPosition)
            load.simdPosition.y = 0.18 * t
        }
    }

    private func belt(_ mount: SCNNode) {
        mount.block(.rubber, [0.278, 0.10, 0.026], [0, 0, 0.118])
        mount.block(.nickel, [0.082, 0.075, 0.025], [0, 0, 0.14])
        mount.block(.steel, [0.058, 0.05, 0.012], [0, 0, 0.154])
        for sign: Float in [-1, 1] {
            mount.block(.rubber, [0.116, 0.10, 0.025], [sign * 0.176, 0, 0.091]).eulerAngles.y = sign * 0.57
            mount.block(.rubber, [0.026, 0.10, 0.145], [sign * 0.22, 0, -0.006])
        }
    }

    private func bridge(_ frame: SCNNode, _ root: SCNNode) -> MovementDrive {
        let load = stack(frame, root, at: [-0.41, 0, -0.55])
        frame.block(.rubber, [0.58, 0.046, 0.426], [0, 0.079, 0.55])
        frame.block(.steel, [0.83, 0.06, 0.12], [-0.095, 0.03, -0.47])
        frame.block(.steel, [0.54, 0.056, 0.12], [0, 0.03, 0.64])
        let rocker = SCNNode()
        rocker.simdPosition = bridgeAxle
        rocker.block(.padding, [0.34, 0.48, 0.075], [0, 0.137, -0.0375], bevel: 0.031)
        let strap = SCNNode()
        belt(strap)
        strap.simdPosition = [0, -0.388, 0.143]
        rocker.addChildNode(strap)
        for sign: Float in [-1, 1] {
            let x = sign * 0.26
            frame.block(.steel, [0.06, 0.06, 1.15], [x, 0.03, 0.08])
            frame.block(.steel, [0.06, bridgeAxle.y, 0.114], [x, bridgeAxle.y / 2, bridgeAxle.z])
            frame.round(.nickel, 0.055, 0.094, at: [x, bridgeAxle.y, bridgeAxle.z]).eulerAngles.z = .pi / 2
            rocker.round(.nickel, 0.024, 0.133, at: [sign * 0.213, 0, 0]).eulerAngles.z = .pi / 2
            rocker.round(.steel, 0.025, 1).span([sign * 0.213, 0, 0], [sign * 0.213, -0.388, 0.082])
        }
        root.addChildNode(rocker)
        return { pose, _, t in
            rocker.simdOrientation = pose.trunk
            load.simdPosition.y = 0.20 * t
        }
    }

    private func pullover(_ frame: SCNNode, _ root: SCNNode) -> MovementDrive {
        frame.addChildNode(MovementEquipment.seat(.overheadExtension))
        let support = SCNNode()
        support.simdPosition = [0, 0.54, 0]
        support.simdOrientation = rotation(-.pi / 6)
        support.block(.padding, [0.34, 0.836, 0.075], [0, 0.335, -0.171], bevel: 0.03)
        support.block(.steel, [0.084, 0.76, 0.055], [0, 0.30, -0.229])
        let strap = SCNNode()
        strap.simdPosition.y = 0.088
        belt(strap)
        support.addChildNode(strap)
        for x: Float in [-0.218, 0.218] {
            support.block(.rubber, [0.026, 0.10, 0.113], [x, 0.088, -0.126])
        }
        support.block(.steel, [0.46, 0.07, 0.052], [0, 0.088, -0.194])
        frame.addChildNode(support)
        frame.block(.steel, [0.84, 0.064, 0.085], [0, 0.032, -0.62])
        frame.block(.steel, [0.61, 0.064, 0.085], [0, 0.032, 0.215])
        frame.block(.steel, [0.08, 0.06, 0.88], [0, 0.03, -0.20])
        frame.round(.steel, 0.035, 1).span([0, 0.05, -0.62], [0, 0.709, -0.357])
        let pivot = support.simdPosition + support.simdOrientation.act([0, 0.509, -0.062])
        let lever = SCNNode()
        lever.simdPosition = pivot
        lever.round(.nickel, 0.016, 0.70, at: [0, 0.298, -0.327]).eulerAngles.z = .pi / 2
        for sign: Float in [-1, 1] {
            let x = sign * 0.341
            let hub = Point3(x, 0, 0)
            let bearing = pivot + Point3(sign * 0.271, 0, 0)
            frame.round(.steel, 0.032, 1).span([bearing.x, 0.04, -0.62], bearing)
            frame.round(.nickel, 0.057, 0.11, at: pivot + Point3(sign * 0.308, 0, 0)).eulerAngles.z = .pi / 2
            let cradle = Point3(x, 0.268, 0.093)
            lever.round(.steel, 0.022, 1).span(hub, cradle)
            lever.round(.steel, 0.021, 1).span(cradle, [x, 0.298, -0.327])
            lever.round(.padding, 0.05, 0.16, at: [sign * 0.251, 0.268, 0.093]).eulerAngles.z = .pi / 2
            lever.round(.nickel, 0.016, 0.21, at: [sign * 0.25, 0.268, 0.093]).eulerAngles.z = .pi / 2
            lever.round(.rubber, 0.019, 0.144, at: [sign * 0.242, 0.298, -0.327]).eulerAngles.z = .pi / 2
            let horn = Point3(x, -0.293, -0.197)
            lever.round(.steel, 0.026, 1).span(hub, horn)
            lever.round(.nickel, 0.024, 0.24, at: horn + Point3(sign * 0.105, 0, 0)).eulerAngles.z = .pi / 2
            let plate = horn + Point3(sign * 0.115, 0, 0)
            lever.round(.rubber, 0.169, 0.049, at: plate).eulerAngles.z = .pi / 2
            lever.round(.steel, 0.111, 0.052, at: plate).eulerAngles.z = .pi / 2
            lever.round(.nickel, 0.049, 0.056, at: plate).eulerAngles.z = .pi / 2
        }
        root.addChildNode(lever)
        return { _, arm, t in
            lever.simdPosition = [0, arm.shoulder.y, arm.shoulder.z]
            lever.simdOrientation = rotation(sweep(t))
        }
    }
}
