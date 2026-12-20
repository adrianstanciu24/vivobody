import SceneKit

struct MovementRopeWork: MovementRecipe {
    let movement: Demonstration

    var camera: (target: Point3, height: Float, width: Float, elevation: Float, angle: Double) {
        switch movement {
        case .pullThrough: ([0, 0.91, -0.19], 1.05, 0.91, 0.12, 1.16)
        case .ropeOverhead: ([0, 1.06, -0.15], 1.22, 0.86, 0.08, 1.12)
        case .cableCrunch: ([0, 1.06, 0.16], 1.21, 0.90, 0.09, 1.28)
        case .bandPull: ([0, 1.20, 0], 1.28, 0.70, 0.045, 0.49)
        case .pikePush: ([0, 0.52, -0.12], 0.69, 0.72, 0.16, 1.19)
        default: ([0, 0.53, -0.06], 0.87, 1.04, 0.56, 0.93)
        }
    }

    func legs(_ j: MovementJoints, _ t: Float, other: Bool) -> MovementJoints.Legs {
        switch movement {
        case .pullThrough:
            return j.stance(width: 0.254, shin: -2, thigh: -27, depth: t, lean: 1.29)
        case .ropeOverhead:
            return j.supportedLeg([j.hip.x, 0.88, 0], foot: [0.145, j.ankle.y, other ? -0.24 : 0.21], pitch: 0.29)
        case .cableCrunch:
            let knee = Point3(j.hip.x, 0.053, 0)
            let hip = knee + Point3(0, 1, 0) * simd_distance(j.hip, j.knee)
            let ankle = knee - Point3(0, 0, simd_distance(j.ankle, j.knee))
            return .init(hip: hip, knee: knee, ankle: ankle, trunk: simd_quatf(angle: 0.12, axis: [1, 0, 0]),
                         footPitch: 2.69, spinePivot: [0, 0.17, 0],
                         chestRotation: simd_quatf(angle: 0.32 + 0.78 * t, axis: [1, 0, 0]))
        case .bandPull:
            return j.legs(.pullUp, t)
        default:
            let shin = simd_distance(j.ankle, j.knee)
            let thigh = simd_distance(j.hip, j.knee)
            let pike = movement == .pikePush
            let ankle = Point3(j.hip.x, 0.22, pike ? -0.62 : -0.86)
            let length = shin + thigh + j.shoulder.y - j.hip.y
            let rise = j.hip.z - j.shoulder.z
            let plank = atan2(rise, length) + acos((0.913 - ankle.y) / hypot(length, rise))
            let pitch = pike ? 0.57 + 0.19 * t : plank
            let up = Point3(0, cos(pitch), sin(pitch))
            let knee = ankle + up * shin
            let trunk = simd_quatf(angle: pike ? 2.62 + 0.23 * t : plank, axis: [1, 0, 0])
            return .init(hip: knee + up * thigh, knee: knee, ankle: ankle, trunk: trunk, footPitch: 1.45)
        }
    }

    func arm(_ j: MovementJoints, _ t: Float, legs: MovementJoints.Legs, other: Bool) -> MovementJoints.Arm {
        let shoulder = legs.torsoPoint(j.shoulder - j.hip)
        let upper = simd_distance(j.shoulder, j.elbow)
        let lower = simd_distance(j.elbow, j.wrist)
        let inward = Point3(-1, 0, 0)
        switch movement {
        case .pullThrough:
            let angle = 0.45 - 1.23 * t
            let reach = simd_normalize(Point3(-0.135, -cos(angle), sin(angle)))
            return .init(shoulder: shoulder, elbow: shoulder + reach * upper,
                         wrist: shoulder + reach * j.armLength, palm: inward)
        case .ropeOverhead:
            let elbow = shoulder + Point3(0, cos(0.38), sin(0.38)) * upper
            let angle = -1.78 + 2.11 * t
            let forearm = simd_normalize(Point3(-0.09, cos(angle), sin(angle)))
            return .init(shoulder: shoulder, elbow: elbow, wrist: elbow + forearm * lower, palm: inward)
        case .cableCrunch:
            let wrist = shoulder + legs.chest.act([-0.01, 0.135, 0.173])
            return j.anchoredArm(shoulder, wrist, pole: legs.chest.act([0.32, -0.85, 1]), palm: inward)
        case .bandPull:
            return j.arm(.pullUp, t, legs: legs)
        case .pikePush:
            return j.anchoredArm(shoulder, [0.239, 0.027, 0.219], pole: [1, 0, -1], palm: [0, -1, 0])
        default:
            let travel = circle(t, other: other)
            let offset = Point3(0.126 - shoulder.x, 0, 0) + travel
            let drop = sqrt(upper * upper - simd_length_squared(offset))
            let elbow = shoulder + offset - Point3(0, drop, 0)
            let center = ballCenter(shoulder, t, other: other)
            // Solve the tangent in each forearm's vertical plane. The near and far
            // elbows sit at different heights when both arms sweep to one side.
            let forward = simd_normalize(Point3(-0.27, 0, 1))
            let delta = center - elbow
            let along = simd_dot(delta, forward)
            let across = simd_dot(delta, Point3(forward.z, 0, -forward.x))
            let radius = sqrt(0.358 * 0.358 - across * across)
            let elevation = atan2(-delta.y, along) - asin(radius / hypot(along, delta.y))
            let direction = forward * cos(elevation) + Point3(0, sin(elevation), 0)
            return .init(shoulder: shoulder, elbow: elbow, wrist: elbow + direction * lower, palm: inward)
        }
    }

    func openHand(other _: Bool) -> Bool {
        movement == .pikePush
    }

    func fingers(_ forearm: Point3, other _: Bool) -> Point3 {
        switch movement {
        case .pikePush: [0, 0, 1]
        case .bandPull: [0, 1, 0]
        default: simd_normalize(forearm)
        }
    }

    func install(_ root: SCNNode, grips: [SCNNode]) -> MovementDrive {
        switch movement {
        case .pikePush: { _, _, _ in }
        case .stirPot: installBall(root)
        case .bandPull: installBand(root, grips: grips)
        default: installRope(root, grips: grips)
        }
    }

    private func circle(_ t: Float, other: Bool) -> Point3 {
        let angle = 2 * Float.pi * t
        return [(other ? -0.075 : 0.075) * sin(angle), 0, 0.063 * (1 - cos(angle))]
    }

    private func ballCenter(_ shoulder: Point3, _ t: Float, other: Bool) -> Point3 {
        // With rolling contact on the floor the top travels twice as far as the axle.
        Point3(0, 0.32, shoulder.z + 0.12) + circle(t, other: other) * 0.5
    }

    private func installBall(_ root: SCNNode) -> MovementDrive {
        let sphere = SCNSphere(radius: 0.32)
        sphere.segmentCount = 64
        let skin = Finish.padding.material()
        skin.diffuse.contents = UIColor(red: 0.16, green: 0.28, blue: 0.36, alpha: 1)
        sphere.materials = [skin]
        let ball = SCNNode(geometry: sphere)
        root.addChildNode(ball)
        for index in -7 ... 7 {
            let height = CGFloat(index) * 0.04
            let rib = SCNTorus(ringRadius: sqrt(0.32 * 0.32 - height * height), pipeRadius: 0.002)
            rib.ringSegmentCount = 64
            rib.pipeSegmentCount = 6
            rib.materials = [Finish.steel.material()]
            let node = SCNNode(geometry: rib)
            node.position.y = Float(height)
            ball.addChildNode(node)
        }
        return { _, arm, t in
            let shift = circle(t, other: false) * 0.5
            ball.simdPosition = ballCenter(arm.shoulder, t, other: false)
            ball.simdOrientation = simd_quatf(angle: shift.z / 0.32, axis: [1, 0, 0])
                * simd_quatf(angle: -shift.x / 0.32, axis: [0, 0, 1])
        }
    }

    private func installBand(_ root: SCNNode, grips: [SCNNode]) -> MovementDrive {
        let bar = MovementEquipment.bar(loaded: false)
        bar.eulerAngles.z = .pi / 2
        root.addChildNode(bar)
        let elastic = Finish.rubber.material()
        elastic.diffuse.contents = UIColor(red: 0.13, green: 0.54, blue: 0.49, alpha: 1)
        let wrap = SCNTorus(ringRadius: 0.019, pipeRadius: 0.007)
        wrap.materials = [elastic]
        let hitch = SCNNode(geometry: wrap)
        hitch.position.y = -0.085
        bar.addChildNode(hitch)
        let straps = [Float(-1), 1].map { _ in
            let strap = root.block(.rubber, [0.007, 1, 0.026], .zero, bevel: 0.002)
            strap.geometry?.materials = [elastic]
            return strap
        }
        let sling = root.block(.rubber, [0.11, 0.008, 0.026], .zero, bevel: 0.003)
        sling.geometry?.materials = [elastic]
        return { legs, _, _ in
            let center = (grips[0].simdPosition + grips[1].simdPosition) * 0.5
            bar.simdPosition = center
            let sole = legs.ankle + Point3(0, -0.061, 0.133)
            sling.simdPosition = sole
            for (index, strap) in straps.enumerated() {
                let sign: Float = index == 0 ? -1 : 1
                strap.span(sole + Point3(0.052 * sign, 0, 0), center + Point3(0.085 + sign * 0.006, -0.019, 0))
            }
        }
    }

    private func installRope(_ root: SCNNode, grips: [SCNNode]) -> MovementDrive {
        let outlet: Point3 = switch movement {
        case .pullThrough: [0, 0.14, -0.91]
        case .ropeOverhead: [0, 2.09, -0.77]
        default: [0, 2.07, 0.72]
        }
        let station = SCNNode()
        let height = outlet.y + 0.115
        let side: Float = outlet.z > 0 ? 1 : -1
        let post = outlet.z + side * 0.19
        station.block(.rubber, [0.37, 0.045, 0.26], [0, 0.0225, post])
        station.block(.steel, [0.084, height, 0.084], [0, height / 2, post])
        station.block(.steel, [0.066, 0.058, 0.15], [0, outlet.y, post - side * 0.07])
        let hub = outlet + Point3(0, 0, side * 0.054)
        station.round(.steel, 0.061, 0.066, at: hub).eulerAngles.z = .pi / 2
        station.round(.nickel, 0.04, 0.07, at: hub).eulerAngles.z = .pi / 2
        station.round(.rubber, 0.016, 0.081, at: hub, sides: 6).eulerAngles.z = .pi / 2
        root.addChildNode(station.flattenedClone())
        let cable = root.round(.steel, 0.005, 1, sides: 12)
        let collar = root.round(.nickel, 0.024, 0.05)
        let branches = grips.map { _ in
            (strand: root.round(.rubber, 0.015, 1, sides: 16), stop: root.round(.steel, 0.032, 0.04))
        }
        return { legs, arm, _ in
            let center = (grips[0].simdPosition + grips[1].simdPosition) * 0.5
            let split: Point3
            if movement == .cableCrunch {
                split = arm.shoulder + legs.chest.act([-arm.shoulder.x, 0.475, 0.20])
            } else {
                let length: Float = movement == .pullThrough ? 0.31 : 0.33
                let width = grips[0].simdPosition.x
                split = center + simd_normalize(outlet - center) * sqrt(length * length - width * width)
            }
            cable.span(split, outlet)
            collar.simdPosition = split
            collar.simdOrientation = cable.simdOrientation
            for (grip, branch) in zip(grips, branches) {
                let end = grip.simdPosition + simd_normalize(grip.simdPosition - split) * 0.068
                branch.strand.span(split, end)
                branch.stop.simdPosition = end
                branch.stop.simdOrientation = branch.strand.simdOrientation
            }
        }
    }
}
