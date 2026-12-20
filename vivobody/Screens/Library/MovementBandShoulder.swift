import SceneKit

struct MovementBandShoulder: MovementRecipe {
    let movement: Demonstration

    private var internalRotation: Bool {
        movement == .bandInternal || movement == .cableInternal
    }

    var camera: (target: Point3, height: Float, width: Float, elevation: Float, angle: Double) {
        switch movement {
        case .bandDepress: ([0.17, 1.04, 0], 1.18, 0.69, 0.07, 2.78)
        case .bandRetract: ([0, 0.92, 0.55], 1.09, 0.98, 0.16, 2.02)
        case .cableExternal: ([-0.24, 0.96, 0.10], 1.08, 0.96, 0.34, 0.29)
        default: ([0.32, 0.96, 0.10], 1.08, 0.85, 0.34, 0.25)
        }
    }

    func legs(_ j: MovementJoints, _: Float, other _: Bool) -> MovementJoints.Legs {
        j.stance(width: 0.14, shin: 0, thigh: 0, depth: 0, lean: 0)
    }

    func openHand(other: Bool) -> Bool {
        other
    }

    func arm(_ j: MovementJoints, _ t: Float, legs: MovementJoints.Legs, other: Bool) -> MovementJoints.Arm {
        if other {
            return j.arm(.walkingLunge, 0, legs: legs)
        }
        var shoulder = legs.torsoPoint(j.shoulder - j.hip)
        let upper, lower, palm: Point3
        switch movement {
        case .bandDepress:
            shoulder.y += 0.038 - 0.065 * t
            upper = simd_normalize([0.19, -1, 0])
            lower = upper
            palm = [upper.y, -upper.x, 0]
        case .bandRetract:
            shoulder.z += 0.043 - 0.074 * t
            upper = simd_normalize([0, -0.17, 1])
            lower = upper
            palm = [-1, 0, 0]
        default:
            upper = simd_normalize([internalRotation ? 0.25 : 0.13, -1, 0.21])
            // Rotate around the humerus rather than world up to preserve the right angle at the elbow.
            let outward = simd_normalize(simd_cross(Point3(0, 0, 1), upper))
            let forward = simd_cross(upper, outward)
            let angle = internalRotation ? 0.56 - 1.36 * t : -0.70 + 1.55 * t
            lower = forward * cos(angle) + outward * sin(angle)
            palm = forward * sin(angle) - outward * cos(angle)
        }
        let elbow = shoulder + upper * simd_distance(j.shoulder, j.elbow)
        return .init(shoulder: shoulder, elbow: elbow, wrist: elbow + lower * simd_distance(j.elbow, j.wrist), palm: palm)
    }

    func install(_ root: SCNNode, grips: [SCNNode]) -> MovementDrive {
        let outlet: Point3 = switch movement {
        case .bandDepress: [0.66, 2.01, 0.04]
        case .bandRetract: [0.15, 0.18, 1.30]
        case .cableExternal: [-0.78, 1.17, 0.31]
        default: [0.96, 1.17, 0.32]
        }
        if internalRotation {
            let roll = Point3(0.171, 1.215, -0.022)
            root.round(.padding, 0.026, 0.17, at: roll).eulerAngles.x = .pi / 2
            root.round(.steel, 0.018, 0.172, at: roll).eulerAngles.x = .pi / 2
        }
        let cable = movement == .cableExternal || movement == .cableInternal
        let line: SCNNode
        if cable {
            let side: Float = internalRotation ? 1 : -1
            let base = outlet + Point3(side * 0.12, -outlet.y, 0)
            root.block(.steel, [0.074, 1.52, 0.074], base + Point3(0, 0.76, 0))
            root.block(.rubber, [0.25, 0.05, 0.34], base + Point3(0, 0.025, 0))
            let wheel = outlet - Point3(0, 0.055, 0)
            root.block(.steel, [0.16, 0.045, 0.032], wheel + Point3(side * 0.06, 0, 0))
            root.round(.rubber, 0.055, 0.046, at: wheel).eulerAngles.x = .pi / 2
            root.round(.nickel, 0.02, 0.052, at: wheel).eulerAngles.x = .pi / 2
            line = root.round(.nickel, 0.0045, 1, sides: 8)
        } else {
            let height = outlet.y + 0.08
            root.round(.steel, 0.026, CGFloat(height), at: [outlet.x, height / 2, outlet.z])
            root.block(.steel, [0.19, 0.045, 0.25], [outlet.x, 0.023, outlet.z])
            root.round(.nickel, 0.04, 0.066, at: outlet)
            line = root.block(.padding, [0.012, 1, 0.038], .zero)
        }
        let grip = grips[0]
        root.addChildNode(grip)
        grip.round(.rubber, 0.016, 0.164)
        let edges = [Float(-1), 1].map { side in
            grip.round(.nickel, 0.019, 0.014, at: [0, side * 0.082, 0])
            return root.round(.steel, 0.009, 1, sides: 10)
        }
        return { _, _, _ in
            let center = grip.simdPosition
            // The high band must pass outside the straight forearm, not through the wrist.
            let offset = movement == .bandDepress ? Point3(0.112, 0.085, 0) : simd_normalize(outlet - center) * 0.125
            let joint = center + offset
            let axis = grip.simdOrientation.act(Point3(0, 0.082, 0))
            edges[0].span(center - axis, joint)
            edges[1].span(center + axis, joint)
            line.span(joint, outlet)
        }
    }
}
