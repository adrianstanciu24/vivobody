//
//  MovementPartner.swift
//  vivobody
//
//  Maintains partner contact with the supported legs during Nordic curls and Copenhagen lifts.
//

import SceneKit

extension MovementRig {
    static func partner(in root: SCNNode, movement: Demonstration, at position: Point3 = .zero) -> (Float) -> Void {
        let scene = SCNScene()
        let partner = MovementRig(scene: scene, channels: [:], movement: movement, activeSide: [:])
        if let body = scene.rootNode.childNode(withName: "bodyPivot", recursively: false) {
            body.name = "partner"
            body.simdPosition = position
            root.addChildNode(body)
        }
        // Reserve 2...3 for the unheated partner on the athlete's 0...1 clock.
        return { t in partner?.pose(movement, progress: t + 2, equipment: nil) }
    }
}

struct MovementNordic: MovementRecipe {
    var camera: (target: Point3, height: Float, width: Float, elevation: Float, angle: Double) {
        ([0, 0.72, 0.05], 0.88, 1.81, 0.16, 1.27)
    }

    func legs(_ j: MovementJoints, _ t: Float, other _: Bool) -> MovementJoints.Legs {
        let partner = t >= 2
        let knee = Point3(j.hip.x, 0.075, partner ? -1.07 : 0)
        let shin = simd_distance(j.knee, j.ankle)
        let ankle = knee + Point3(0, 0.06, -sqrt(shin * shin - 0.0036))
        let trunk = simd_quatf(angle: partner ? 1.42 : 1.04 * t, axis: [1, 0, 0])
        let hip = knee + (partner ? Point3(0, 1, 0) : trunk.act([0, 1, 0])) * simd_distance(j.hip, j.knee)
        return .init(hip: hip, knee: knee, ankle: ankle, trunk: trunk, footPitch: 2.56)
    }

    func arm(_ j: MovementJoints, _ t: Float, legs: MovementJoints.Legs, other _: Bool) -> MovementJoints.Arm {
        let origin = legs.torsoPoint(j.shoulder - j.hip)
        let wrist = t >= 2 ? Point3(j.hip.x, 0.205, -0.405) : origin + Point3(0, -0.12, 0.5)
        var arm = j.anchoredArm(origin, wrist, pole: [1, -1, 0], palm: [0, -1, 0])
        arm.fingers = [0, 0, 1]
        return arm
    }

    func openHand(other _: Bool) -> Bool {
        true
    }

    func install(_ root: SCNNode, grips _: [SCNNode]) -> MovementDrive {
        root.block(.padding, [0.64, 0.025, 1.78], [0, -0.0125, -0.69])
        let partner = MovementRig.partner(in: root, movement: .nordic)
        return { _, _, t in partner(t) }
    }
}

struct MovementCopenhagen: MovementRecipe {
    var camera: (target: Point3, height: Float, width: Float, elevation: Float, angle: Double) {
        ([-0.04, 0.68, -0.15], 0.84, 1.12, 0.15, -0.3)
    }

    private let support = Point3(0.52, 0, -0.52)

    func legs(_ j: MovementJoints, _ t: Float, other: Bool) -> MovementJoints.Legs {
        if t >= 2 {
            return j.supportedLeg([j.hip.x, 0.745, 0], foot: [0.24, j.ankle.y, 0], pitch: 1.08 - 0.32 * (t - 2))
        }
        // In the rolled rig, local X is height and local -Y runs toward the partner.
        let trunk = simd_quatf(angle: -0.13 + 0.33 * t, axis: [0, 0, 1])
        let mirror = Point3(other ? -1 : 1, 1, 1)
        let shoulder = Point3(0.043 + simd_distance(j.shoulder, j.elbow), 0.56, 0)
        let offset = j.hip * mirror - j.shoulder * Point3(-1, 1, 1)
        let hip = shoulder + trunk.act(offset)
        let thigh = simd_distance(j.hip, j.knee)
        let length = thigh + simd_distance(j.knee, j.ankle)
        let rise = (other ? 0.05 + 0.74 * t : 0.89) - hip.x
        let axis = Point3(rise, -sqrt(length * length - rise * rise), 0) / length
        return .init(hip: hip * mirror, knee: (hip + axis * thigh) * mirror, ankle: (hip + axis * length) * mirror,
                     trunk: trunk, footRoll: mirror.x * asin(axis.x))
    }

    func arm(_ j: MovementJoints, _ t: Float, legs: MovementJoints.Legs, other: Bool) -> MovementJoints.Arm {
        let mirror = Point3(other ? -1 : 1, 1, 1)
        let origin = legs.torsoPoint(j.shoulder * mirror - j.hip) * mirror
        if t >= 2 {
            let upper = self.legs(j, t - 2, other: false)
            let contact = other ? upper.knee : upper.ankle
            let wrist = Point3(-contact.y, contact.x - 0.085, contact.z - 0.14) - support
            var arm = j.anchoredArm(origin, wrist * mirror, pole: [1, -1, -1], palm: [0, 1, 0])
            arm.fingers = [0, 0, 1]
            return arm
        }
        if other {
            let elbow = origin + Point3(simd_distance(j.shoulder, j.elbow), 0, 0)
            return .init(shoulder: origin, elbow: elbow, wrist: elbow + Point3(0, 0, simd_distance(j.elbow, j.wrist)),
                         palm: [1, 0, 0], fingers: [0, 0, 1])
        }
        let wrist = origin + legs.trunk.act([0.03, -0.51, 0.073])
        return j.anchoredArm(origin, wrist, pole: [1, 0, -1], palm: [-1, 0, 0])
    }

    func openHand(other _: Bool) -> Bool {
        true
    }

    func install(_ root: SCNNode, grips _: [SCNNode]) -> MovementDrive {
        root.childNode(withName: "bodyPivot", recursively: false)?.eulerAngles.z = .pi / 2
        let partner = MovementRig.partner(in: root, movement: .copenhagen, at: support)
        return { _, _, t in partner(t) }
    }
}
