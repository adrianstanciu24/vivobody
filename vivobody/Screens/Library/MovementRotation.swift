import SceneKit

struct MovementRotation: MovementRecipe {
    let movement: Demonstration

    var camera: (target: Point3, height: Float, width: Float, elevation: Float, angle: Double) {
        switch movement {
        case .landmineRotation: ([0, 0.92, 0.59], 1.13, 1.09, 0.22, 0.57)
        case .russianTwist: ([0, 0.46, 0.11], 0.60, 0.83, 0.51, 0.62)
        case .wallPress: ([0, 0.90, 0.19], 1.07, 0.74, 0.1, 1.83)
        default: ([0.43, 0.92, 0.29], 1.12, 1.02, 0.23, -0.48)
        }
    }

    private var landmine: MovementLandmine {
        MovementLandmine(movement: .landmineRotation)
    }

    func legs(_ j: MovementJoints, _ t: Float, other: Bool) -> MovementJoints.Legs {
        let turn = 1 - 2 * t
        let yaw = simd_quatf(angle: 0.21 * turn, axis: [0, 1, 0])
        var base: MovementJoints.Legs
        let angle: Float
        switch movement {
        case .russianTwist:
            base = j.supportedLeg([j.hip.x, 0.111, -0.16], foot: [0.14, j.ankle.y, 0.49], pitch: -0.37)
            angle = 0.82 * t
        case .landmineRotation:
            let stance = j.stance(width: 0.198, shin: 6, thigh: -6, depth: 1, lean: 0)
            let side: Float = other ? -1 : 1
            let shift = yaw.act([side * j.hip.x, 0, 0]) * Point3(side, 1, 1)
            let center = Point3(0, stance.hip.y - 0.009, stance.hip.z)
            let leg = j.supportedLeg(center + shift, foot: stance.ankle, pitch: 0)
            base = .init(hip: leg.hip, knee: leg.knee, ankle: leg.ankle, trunk: yaw, footYaw: side * turn * 0.19)
            angle = 0.51 * turn
        case .bandTwist:
            base = j.stance(width: 0.18, shin: 4, thigh: 4, depth: 0, lean: 0)
            angle = 0.77 * turn
        case .pallofPress:
            return j.stance(width: 0.13, shin: 9, thigh: -7, depth: 1, lean: 0)
        default:
            return j.stance(width: movement == .wallPress ? 0.18 : 0.056, shin: 4, thigh: 4, depth: 0, lean: 0)
        }
        base.spinePivot = [-j.hip.x, 0.15, 0]
        base.chestRotation = base.trunk * simd_quatf(angle: angle, axis: [0, 1, 0])
        return base
    }

    func arm(_ j: MovementJoints, _ t: Float, legs: MovementJoints.Legs, other: Bool) -> MovementJoints.Arm {
        let sign: Float = other ? -1 : 1
        let mirror = Point3(sign, 1, 1)
        let shoulder = legs.torsoPoint(j.shoulder * mirror - j.hip)
        let inward = legs.chest.act([-sign, 0, 0])
        let target: Point3
        let palm: Point3
        switch movement {
        case .wallPress:
            target = shoulder + Point3(0, 0, j.armLength)
            palm = [0, 0, 1]
        case .landmineRotation:
            target = landmine.rotatingGrip(t) + Point3(sign * 0.055, -0.055, -0.055)
            palm = [-sign, 0, 0]
        case .russianTwist:
            target = shoulder + legs.chest.act([sign * (0.14 - j.shoulder.x), -0.105, 0.23])
            palm = inward
        default:
            let press: Float = movement == .pallofPress ? t : 1
            let start = Point3(-sign * 0.12, -0.117, 0.156)
            let end = simd_normalize(Point3(-sign * 0.12, 0, 0.50)) * j.armLength
            target = shoulder + legs.chest.act(simd_mix(start, end, Point3(repeating: press)))
            palm = inward
        }
        return j.anchoredArm(shoulder * mirror, target * mirror, pole: [0.28, -1, -0.3], palm: palm * mirror)
    }

    func openHand(other _: Bool) -> Bool {
        movement == .wallPress
    }

    func fingers(_ forearm: Point3, other _: Bool) -> Point3 {
        switch movement {
        case .wallPress: [0, 1, 0]
        case .landmineRotation: simd_normalize(Point3(0, 1, 1))
        case .pallofPress, .pallofHold: [0, 0, 1]
        default: forearm
        }
    }

    func install(_ root: SCNNode, grips: [SCNNode]) -> MovementDrive {
        if movement == .landmineRotation {
            return landmine.install(root, grips: grips)
        }
        if movement == .wallPress {
            let wall = root.block(.steel, [1.05, 1.88, 0.04], .zero)
            return { _, arm, _ in wall.simdPosition = [0, 0.94, arm.wrist.z + 0.043] }
        }
        let cable = movement == .pallofPress
        let outlet = Point3(1.12, cable ? 1.335 : 1.44, 0.48)
        root.block(.steel, [0.062, 1.81, 0.062], [1.20, 0.905, outlet.z])
        root.block(.rubber, [0.18, 0.046, 0.47], [1.20, 0.023, outlet.z])
        root.round(.nickel, 0.067, 0.051, at: outlet + Point3(0.05, 0, 0)).eulerAngles.x = .pi / 2
        let line = root.round(cable ? .nickel : .padding, cable ? 0.005 : 0.013, 1)
        let handle = root.round(.rubber, 0.019, 0.169)
        return { _, _, _ in
            let center = (grips[0].simdPosition + grips[1].simdPosition) / 2
            handle.simdPosition = center
            handle.simdOrientation = simd_quatf(from: [0, 1, 0], to: simd_normalize(grips[0].simdPosition - grips[1].simdPosition))
            line.span(center, outlet)
        }
    }
}
