//
//  MovementFlywheel.swift
//  vivobody
//
//  Couples fixed-knee hip rotation to cable travel and flywheel motion.
//

import SceneKit

struct MovementFlywheel: MovementRecipe {
    var camera: (target: Point3, height: Float, width: Float, elevation: Float, angle: Double) {
        ([-0.21, 0.88, 0.14], 1.02, 1.05, 0.17, 0.29)
    }

    func legs(_ j: MovementJoints, _ t: Float, other: Bool) -> MovementJoints.Legs {
        let hip = Point3(j.hip.x, 0.868, 0)
        let knee = hip + Point3(0, 0, simd_distance(j.hip, j.knee))
        let angle: Float = other ? 0 : 0.66 * t
        let ankle = knee + Point3(sin(angle), -cos(angle), 0) * simd_distance(j.knee, j.ankle)
        return .init(hip: hip, knee: knee, ankle: ankle, trunk: simd_quatf(angle: 0, axis: [1, 0, 0]),
                     footRoll: angle, thighTwist: angle)
    }

    func arm(_ j: MovementJoints, _: Float, legs: MovementJoints.Legs, other: Bool) -> MovementJoints.Arm {
        let origin = legs.torsoPoint(j.shoulder - j.hip)
        let wrist = Point3(-0.087, origin.y - (other ? 0.10 : 0.052), 0.119)
        var arm = j.anchoredArm(origin, wrist, pole: [1, -1, 1], palm: [0, 0, -1])
        arm.fingers = [-0.8, 0.6, 0]
        return arm
    }

    func openHand(other _: Bool) -> Bool {
        true
    }

    func install(_ root: SCNNode, grips _: [SCNNode]) -> MovementDrive {
        root.block(.steel, [0.56, 0.05, 0.58], [0, 0.025, 0.04])
        root.round(.steel, 0.096, 0.39, at: [0, 0.23, 0.04])
        root.round(.nickel, 0.061, 0.26, at: [0, 0.55, 0.04])
        root.block(.padding, [0.62, 0.09, 0.64], [0, 0.705, 0.04], bevel: 0.025)
        for side: Float in [-1, 1] {
            let anchor = Point3(side * 0.29, 0.72, 0.08)
            let hip = Point3(side * 0.102, 0.96, 0.106)
            root.block(.rubber, [0.04, 1, 0.024], .zero).span(anchor, hip)
            root.block(.rubber, [0.04, 1, 0.024], .zero).span(hip, [side * 0.07, 0.75, -0.19])
        }
        root.round(.rubber, 0.101, 0.065, at: [0.109, 0.862, 0.30]).eulerAngles.x = .pi / 2

        let center = Point3(-0.73, 0.29, 0.61)
        root.block(.steel, [0.51, 0.65, 0.046], [-0.73, 0.325, 0.51])
        root.round(.nickel, 0.055, 0.16, at: center).eulerAngles.x = .pi / 2
        let wheel = SCNNode()
        wheel.simdPosition = center
        root.addChildNode(wheel)
        wheel.round(.rubber, 0.22, 0.045).eulerAngles.x = .pi / 2
        wheel.round(.steel, 0.185, 0.05).eulerAngles.x = .pi / 2
        wheel.round(.nickel, 0.032, 0.044, at: [0, 0.15, 0.033]).eulerAngles.x = .pi / 2
        let outlet = center + Point3(0, 0.055, 0.06)
        let cable = root.round(.nickel, 0.005, 1)
        let cuff = root.round(.rubber, 0.056, 0.082)
        let ring = SCNTorus(ringRadius: 0.025, pipeRadius: 0.005)
        ring.materials = [Finish.nickel.material()]
        let clip = SCNNode(geometry: ring)
        root.addChildNode(clip)
        return { legs, _, _ in
            cuff.simdPosition = legs.ankle + simd_normalize(legs.knee - legs.ankle) * 0.063
            cuff.eulerAngles.z = legs.footRoll
            let eye = cuff.simdPosition + Point3(0, 0, 0.055)
            let direction = simd_normalize(outlet - eye)
            clip.simdPosition = eye + direction * 0.025
            clip.simdOrientation = simd_quatf(from: [0, 1, 0], to: simd_normalize(simd_cross(direction, [0, 0, 1])))
            cable.span(outlet, eye + direction * 0.05)
            wheel.eulerAngles.z = -simd_distance(outlet, eye) / 0.055
        }
    }
}
