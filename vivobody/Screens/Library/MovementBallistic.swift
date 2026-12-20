import SceneKit

struct MovementBallistic: MovementRecipe {
    let movement: Demonstration

    var camera: (target: Point3, height: Float, width: Float, elevation: Float, angle: Double) {
        movement == .speedPull ? ([0, 1.17, 0], 1.28, 0.65, 0.06, 2.27) : ([0, 0.91, 0.14], 1.06, 0.98, 0.09, 1.14)
    }

    private let handle = Point3(0.18, 2.088, 0.126)

    func legs(_ j: MovementJoints, _ t: Float, other _: Bool) -> MovementJoints.Legs {
        if movement == .speedPull {
            let load: Float = t < 0.36 ? t / 0.36 : (1 - t) / 0.64
            let lift = 0.5 - 0.5 * cos(.pi * load)
            let span = handle.z - (j.shoulder.z - j.hip.z)
            let start = handle.y - 0.078 - sqrt(j.armLength * j.armLength - span * span - 0.031 * 0.031)
            let hip = Point3(j.hip.x, start - j.shoulder.y + j.hip.y + 0.471 * lift, 0)
            let knee = hip + Point3(0, -cos(0.23), sin(0.23)) * simd_distance(j.hip, j.knee)
            let ankle = knee + Point3(0, -cos(0.19), -sin(0.19)) * simd_distance(j.knee, j.ankle)
            return .init(hip: hip, knee: knee, ankle: ankle, trunk: simd_quatf(angle: 0, axis: [1, 0, 0]), footPitch: 0.31)
        }
        let depth = 1 - j.smooth(t, 0.045, 0.307) + j.smooth(t, 0.746, 1)
        return j.stance(width: 0.236, shin: 9, thigh: -44, depth: depth, lean: 1.03, upright: 1)
    }

    func arm(_ j: MovementJoints, _ t: Float, legs: MovementJoints.Legs, other _: Bool) -> MovementJoints.Arm {
        let shoulder = legs.torsoPoint(j.shoulder - j.hip)
        if movement == .speedPull {
            let wrist = handle + Point3(0.03, -0.078, 0)
            var arm = j.anchoredArm(shoulder, wrist, pole: [0.26, -1, -0.33], palm: [-1, 0, 0])
            arm.fingers = [0, 1, 0]
            return arm
        }
        let drive = j.smooth(t, 0.151, 0.478) - j.smooth(t, 0.546, 0.994)
        let angle = -0.82 + (.pi / 2 + 0.82) * drive
        let direction = Point3(0, -cos(angle), sin(angle))
        let palm = Point3(0, -sin(angle), -cos(angle))
        let lateral = 0.037 - shoulder.x
        let path = Point3(lateral, 0, 0) + direction * sqrt(j.armLength * j.armLength - lateral * lateral)
        let elbow = shoulder + path * (simd_distance(j.shoulder, j.elbow) / j.armLength)
        return .init(shoulder: shoulder, elbow: elbow, wrist: shoulder + path, palm: palm, fingers: direction)
    }

    func install(_ root: SCNNode, grips: [SCNNode]) -> MovementDrive {
        if movement == .speedPull {
            for sign: Float in [-1, 1] {
                let center = handle * Point3(sign, 1, 1)
                root.round(.rubber, 0.017, 0.337, at: center).eulerAngles.x = .pi / 2
                root.block(.steel, [0.045, 0.122, 0.048], center + Point3(0, 0.055, -0.166))
            }
            root.block(.steel, [0.708, 0.058, 0.052], [0, handle.y + 0.116, handle.z - 0.166])
            return { _, _, _ in }
        }
        let bell = MovementSingleHinge(movement: .singleBell).kettlebell()
        root.addChildNode(bell)
        return { _, arm, _ in
            bell.simdPosition = (grips[0].simdPosition + grips[1].simdPosition) / 2
            let path = arm.wrist - arm.shoulder
            bell.eulerAngles.x = -atan2(path.z, -path.y)
        }
    }
}
