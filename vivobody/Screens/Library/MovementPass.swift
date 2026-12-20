import SceneKit

extension MovementEquipment {
    static func medicineBall() -> SCNNode {
        let sphere = SCNSphere(radius: 0.115)
        sphere.materials = [Finish.rubber.material()]
        let ball = SCNNode(geometry: sphere)
        let seam = SCNTorus(ringRadius: 0.114, pipeRadius: 0.002)
        seam.materials = [Finish.nickel.material()]
        ball.addChildNode(SCNNode(geometry: seam))
        let cross = SCNNode(geometry: seam)
        cross.eulerAngles.x = .pi / 2
        ball.addChildNode(cross)
        return ball
    }
}

struct MovementPass: MovementRecipe {
    var camera: (target: Point3, height: Float, width: Float, elevation: Float, angle: Double) {
        ([0, 0.86, -0.095], 1.06, 1.09, 0.19, 1.12)
    }

    private let z: Float = -0.394
    private let drop: Float = 1.20
    private let reach: Float = 0.653

    private func ballHeight(_ t: Float) -> Float {
        let fall = simd_clamp((t - 0.17) / 0.156, 0, 1)
        let absorb = simd_smoothstep(Float(0.326), 0.389, t)
        let launch = simd_clamp((t - 0.389) / 0.077, 0, 1)
        let flight = simd_clamp((t - 0.466) / 0.206, 0, 1)
        let catchDip = sin(.pi * simd_smoothstep(Float(0.672), 0.915, t))
        return drop - (drop - reach) * fall * fall - 0.302 * (absorb - launch * launch)
            + (drop - reach) * flight + 0.29 * flight * (1 - flight) - 0.068 * catchDip
    }

    func legs(_ j: MovementJoints, _ t: Float, other _: Bool) -> MovementJoints.Legs {
        if t >= 2 {
            return j.supportedLeg([j.hip.x, 0.866, -0.801], foot: [0.326, j.ankle.y, -0.76], pitch: 0.12)
        }
        let hip = Point3(j.hip.x, 0.13, 0)
        let knee = hip + simd_normalize(Point3(0, -0.08, 1)) * simd_distance(j.hip, j.knee)
        let ankle = knee + simd_normalize(Point3(0, -0.04, 1)) * simd_distance(j.knee, j.ankle)
        return .init(hip: hip, knee: knee, ankle: ankle, trunk: simd_quatf(angle: -.pi / 2, axis: [1, 0, 0]), footPitch: -.pi / 2)
    }

    func arm(_ j: MovementJoints, _ t: Float, legs: MovementJoints.Legs, other _: Bool) -> MovementJoints.Arm {
        let partner = t >= 2
        let time = partner ? t - 2 : t
        let origin = legs.torsoPoint(j.shoulder - j.hip)
        let open = partner ? j.smooth(time, 0.154, 0.21) - j.smooth(time, 0.584, 0.674) :
            1 - j.smooth(time, 0.22, 0.326) + j.smooth(time, 0.466, 0.532)
        let height = partner ? (time < 0.672 ? drop : ballHeight(time)) : min(reach, ballHeight(time))
        let target = Point3(0.139 + 0.089 * open, height, z)
        let direction: Point3 = partner ? [0, 0, 1] : [0, 1, 0]
        var arm = j.anchoredArm(origin, target - direction * 0.087, pole: partner ? [0.65, -1, -0.43] : [1, -0.43, 0.22], palm: [-1, 0, 0])
        arm.fingers = direction
        return arm
    }

    func openHand(other _: Bool) -> Bool {
        true
    }

    func install(_ root: SCNNode, grips _: [SCNNode]) -> MovementDrive {
        let ball = MovementEquipment.medicineBall()
        root.addChildNode(ball)
        let scene = SCNScene()
        let partner = MovementRig(scene: scene, channels: [:], movement: .chestPass, activeSide: [:])
        if let body = scene.rootNode.childNode(withName: "bodyPivot", recursively: false) {
            body.name = "partner"
            root.addChildNode(body)
        }
        return { _, _, t in
            // A second unheated rig follows the same drop clock without installing another ball.
            partner?.pose(.chestPass, progress: t + 2, equipment: nil)
            ball.simdPosition = [0, self.ballHeight(t), self.z]
        }
    }
}
