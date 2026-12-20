//
//  MovementWallHandstand.swift
//  vivobody
//
//  Constrains the inverted press between fixed grips, a wall and a head pad.
//

import SceneKit

struct MovementWallHandstand: MovementRecipe {
    var camera: (target: Point3, height: Float, width: Float, elevation: Float, angle: Double) {
        ([0, 1.11, 0.075], 1.25, 0.68, 0.07, 0.82)
    }

    private let gripHeight: Float = 0.125
    private let trunk = simd_quatf(angle: 0.16, axis: [1, 0, 0])

    private func wrist(_ j: MovementJoints) -> Point3 {
        [j.shoulder.x + 0.13, -gripHeight - 0.078, 0]
    }

    func legs(_ j: MovementJoints, _ t: Float, other _: Bool) -> MovementJoints.Legs {
        let up = trunk.act(Point3(0, 1, 0))
        let thigh = simd_distance(j.hip, j.knee)
        let length = thigh + simd_distance(j.knee, j.ankle)
        let depth = -0.046 + length * up.z
        let shoulder = trunk.act(j.shoulder - j.hip)
        let reach = hypot(wrist(j).x - j.shoulder.x, depth + shoulder.z)
        let top = wrist(j).y - sqrt(j.armLength * j.armLength - reach * reach) - shoulder.y
        // The inverted rig's crown is 1.789 m above the rest origin.
        let bottom = -0.15 - trunk.act(Point3(0, 1.789, -0.012) - j.hip).y
        let hip = Point3(j.hip.x, top + (bottom - top) * t, depth)
        return .init(hip: hip, knee: hip - up * thigh, ankle: hip - up * length, trunk: trunk)
    }

    func arm(_ j: MovementJoints, _: Float, legs: MovementJoints.Legs, other _: Bool) -> MovementJoints.Arm {
        let origin = legs.torsoPoint(j.shoulder - j.hip)
        var arm = j.anchoredArm(origin, wrist(j), pole: [1, 0, -0.23], palm: [-1, 0, 0])
        arm.fingers = [0, 1, 0]
        return arm
    }

    func install(_ root: SCNNode, grips _: [SCNNode]) -> MovementDrive {
        root.childNode(withName: "bodyPivot", recursively: false)?.eulerAngles.z = .pi
        let wall = root.block(.steel, [1.05, 2.3, 0.02], [0, 1.15, -0.11])
        wall.opacity = 0.24
        root.block(.padding, [0.32, 0.15, 0.31], [0, 0.075, 0.225], bevel: 0.025)
        var bars: [SCNNode] = []
        for _ in 0 ..< 2 {
            let bar = root.block(.rubber, [0.12, 0.024, 0.19], [0, 0.012, 0])
            for z: Float in [-0.073, 0.073] {
                bar.round(.steel, 0.015, 0.1, at: [0, 0.062, z])
            }
            bar.round(.nickel, 0.017, 0.18, at: [0, gripHeight - 0.012, 0]).eulerAngles.x = .pi / 2
            bars.append(bar)
        }
        return { _, arm, _ in
            bars[0].simdPosition.x = arm.shoulder.x + 0.10
            bars[1].simdPosition.x = -bars[0].simdPosition.x
        }
    }
}
