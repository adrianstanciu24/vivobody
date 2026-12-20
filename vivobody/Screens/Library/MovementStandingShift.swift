import SceneKit

struct MovementStandingShift: MovementRecipe {
    let movement: Demonstration

    var camera: (target: Point3, height: Float, width: Float, elevation: Float, angle: Double) {
        movement == .bellRotate ? ([0, 0.57, 0.11], 0.80, 0.90, 0.36, 0.85) : ([0.42, 0.88, 0], 1.08, 0.99, 0.13, 0.25)
    }

    private let step: Float = 1.055

    func legs(_ j: MovementJoints, _ t: Float, other: Bool) -> MovementJoints.Legs {
        if movement == .bellRotate {
            var base = j.stance(width: 0.174, shin: 0, thigh: -31, depth: 1, lean: 1.54)
            base.spinePivot = [-j.hip.x, 0.14, 0]
            base.chestRotation = base.trunk * simd_quatf(angle: 0.66 * t, axis: [0, 1, 0])
            return base
        }
        let travel = j.smooth(t, 0, 0.67)
        let sink = j.smooth(t, 0.61, 1)
        let thigh = simd_distance(j.hip, j.knee)
        let shin = simd_distance(j.knee, j.ankle)
        let shift = 0.5 * step * travel + 0.21 * sink
        let lateral = shift - j.hip.x + 0.053
        let back = 0.218 * sink
        let height = j.ankle.y + sqrt(pow(thigh + shin, 2) - lateral * lateral - back * back)
        let hip = Point3(j.hip.x + (other ? -shift : shift), height, -back)
        let lift: Float = other ? 0 : 0.073 * sin(.pi * travel)
        let foot = Point3(0.053 + (other ? 0 : step * travel), j.ankle.y + lift, 0)
        let knee = j.bend(hip, foot, lengths: (thigh, shin), pole: [0.42, 0, 1])
        return .init(hip: hip, knee: knee, ankle: foot, trunk: simd_quatf(angle: 0.46 * sink, axis: [1, 0, 0]))
    }

    func arm(_ j: MovementJoints, _ t: Float, legs: MovementJoints.Legs, other: Bool) -> MovementJoints.Arm {
        let mirror = Point3(other ? -1 : 1, 1, 1)
        let origin = legs.torsoPoint(j.shoulder * mirror - j.hip) * mirror
        if movement == .lateralLunge {
            let target = origin + legs.trunk.act(Point3(-0.124, -0.092, 0.305))
            return j.anchoredArm(origin, target, pole: [0.26, -1, 0], palm: [-1, 0, 0])
        }
        if other {
            return j.anchoredArm(origin, [0.271, 0.49, 0.295], pole: [0.34, 0, -1], palm: [0, -1, 0])
        }
        let path = Point3(0.132 * t, -j.armLength + 0.31 * t, -0.123 * t)
        return j.anchoredArm(origin, origin + path, pole: [0.23, 0, -1], palm: [-1, 0, 0])
    }

    func fingers(_ forearm: Point3, other: Bool) -> Point3 {
        if movement == .lateralLunge {
            return forearm
        }
        return other ? [0, 0, 1] : [0, -1, 0]
    }

    func openHand(other: Bool) -> Bool {
        other || movement == .lateralLunge
    }

    func install(_ root: SCNNode, grips: [SCNNode]) -> MovementDrive {
        if movement == .lateralLunge {
            for x: Float in [0.053, step + 0.053] {
                root.block(.nickel, [0.15, 0.005, 0.034], [x, 0, 0.249])
            }
            return { _, _, _ in }
        }
        root.block(.padding, [0.37, 0.068, 0.87], [-0.31, 0.426, 0.48], bevel: 0.024)
        for z: Float in [0.15, 0.81] {
            root.block(.steel, [0.068, 0.40, 0.071], [-0.31, 0.20, z])
            root.block(.steel, [0.39, 0.05, 0.071], [-0.31, 0.025, z])
        }
        return MovementSingleHinge(movement: .singleBell).install(root, grips: grips)
    }
}
