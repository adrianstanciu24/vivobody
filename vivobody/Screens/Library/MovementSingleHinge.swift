import SceneKit

struct MovementSingleHinge: MovementRecipe {
    let movement: Demonstration

    var camera: (target: Point3, height: Float, width: Float, elevation: Float, angle: Double) {
        switch movement {
        case .bellPress: ([0, 1.05, 0], 1.18, 0.62, 0.06, 0.72)
        case .singleBell: ([0, 0.86, -0.10], 1.04, 1.05, 0.13, 0.87)
        case .singleBar: ([0, 0.85, -0.22], 1.08, 1.14, 0.12, 1.08)
        default: ([0, 0.85, -0.24], 1.04, 1.08, 0.14, movement == .contraHinge ? -0.92 : 0.92)
        }
    }

    private func depth(_ t: Float) -> Float {
        movement == .singleBell ? t : 1 - t
    }

    func legs(_ j: MovementJoints, _ t: Float, other: Bool) -> MovementJoints.Legs {
        if movement == .bellPress {
            return j.stance(width: j.shoulder.x, shin: 0, thigh: 0, depth: 0, lean: 0)
        }
        let d = depth(t)
        let bar = movement == .singleBar
        let stance = bar ? barStance(j, d) : romanianStance(j, d)
        guard other else { return stance }
        let reach: Float = movement == .singleBell ? 1.06 : 1.48
        let upper = 0.20 + (reach - 0.20) * d
        let lower = bar ? upper : upper + 0.46 - 0.33 * d
        let knee = stance.hip + Point3(0, -cos(upper), -sin(upper)) * simd_distance(j.hip, j.knee)
        let ankle = knee + Point3(0, -cos(lower), -sin(lower)) * simd_distance(j.knee, j.ankle)
        return .init(hip: stance.hip, knee: knee, ankle: ankle, trunk: stance.trunk, footPitch: 1.36 * d)
    }

    private func barStance(_ j: MovementJoints, _ d: Float) -> MovementJoints.Legs {
        func stance(_ depth: Float, lean: Float) -> MovementJoints.Legs {
            j.stance(width: 0.035, shin: 1, thigh: -40, depth: depth, lean: lean)
        }
        // Solve the shoulder arc against full arm reach at plate contact.
        let bottom = stance(1, lean: 0)
        let y = Demonstration.plateRadius + 0.078 - bottom.hip.y
        let z = bottom.knee.z + 0.134 - bottom.hip.z
        let offset = j.shoulder - j.hip
        let span = hypot(y, z)
        let radius = hypot(offset.y, offset.z)
        let cosine = (span * span + radius * radius - j.armLength * j.armLength) / (2 * span * radius)
        let pitch = atan2(z, y) - acos(simd_clamp(cosine, -1, 1)) - atan2(offset.z, offset.y)
        return stance(d, lean: pitch)
    }

    private func romanianStance(_ j: MovementJoints, _ d: Float) -> MovementJoints.Legs {
        let bell = movement == .singleBell
        let foot = Point3(movement == .contraHinge ? 0.01 : 0.055, j.ankle.y, j.ankle.z)
        let shin = simd_distance(j.knee, j.ankle)
        let thigh = simd_distance(j.hip, j.knee)
        let lateral = (j.hip.x - foot.x) / (shin + thigh)
        let span = sqrt(1 - lateral * lateral)
        // Rotate both segments together to preserve the soft knee through the hinge.
        func segment(_ angle: Float) -> Point3 {
            Point3(lateral, span * cos(angle), span * sin(angle))
        }
        let pitch = 0.185 - (bell ? 0.21 : 0.30) * d
        let knee = foot + segment(pitch) * shin
        let hip = knee + segment(pitch - .pi / 12) * thigh
        let trunk = simd_quatf(angle: (bell ? 1.09 : 1.68) * d, axis: [1, 0, 0])
        return .init(hip: hip, knee: knee, ankle: foot, trunk: trunk)
    }

    func openHand(other: Bool) -> Bool {
        movement != .singleBar && other != (movement == .contraHinge)
    }

    func fingers(_ forearm: Point3, other: Bool) -> Point3 {
        movement == .bellPress || openHand(other: other) ? forearm : [0, -1, 0]
    }

    func arm(_ j: MovementJoints, _ t: Float, legs: MovementJoints.Legs, other: Bool) -> MovementJoints.Arm {
        let shoulder = legs.torsoPoint(j.shoulder - j.hip)
        let d = depth(t)
        if openHand(other: other) {
            let spread: Float = movement == .bellPress ? 0.22 : 0.24 + 0.89 * d
            let upper = Point3(sin(spread), -cos(spread), 0)
            let elbow = shoulder + upper * simd_distance(j.shoulder, j.elbow)
            let lower = simd_normalize(upper + Point3(0, 0, 0.23))
            let wrist = elbow + lower * simd_distance(j.elbow, j.wrist)
            return .init(shoulder: shoulder, elbow: elbow, wrist: wrist, palm: [-cos(spread), -sin(spread), 0])
        }
        if movement == .bellPress {
            let origin = shoulder + Point3(0, 0.037 * t, 0)
            let rack = Point3(0.073, 0.033, 0.20)
            var path = simd_mix(rack, Point3(0, j.armLength, 0), Point3(t * t, t, t * t))
            path.x += 0.075 * sin(.pi * t)
            return j.anchoredArm(origin, origin + path, pole: [0.54, -1, 0.52], palm: [-0.86 + 0.38 * t, 0, 0.52 + 0.36 * t])
        }
        let bar = movement == .singleBar
        let bell = movement == .singleBell
        let dx: Float = bar ? 0 : 0.15 - (bell ? 0.035 : 0.12) * d
        let dz: Float = if bar {
            legs.knee.z + 0.134 + 0.045 * (1 - d) - shoulder.z
        } else if bell {
            0.075 - 0.26 * d
        } else {
            0.06 * (1 - d)
        }
        let drop = sqrt(j.armLength * j.armLength - dx * dx - dz * dz)
        let path = Point3(dx, -drop, dz)
        let elbow = shoulder + path * (simd_distance(j.shoulder, j.elbow) / j.armLength)
        return .init(shoulder: shoulder, elbow: elbow, wrist: shoulder + path, palm: bar ? [0, 0, -1] : [-1, 0, 0])
    }

    func install(_ root: SCNNode, grips: [SCNNode]) -> MovementDrive {
        switch movement {
        case .singleBar:
            let bar = MovementEquipment.bar(loaded: true)
            bar.eulerAngles.z = .pi / 2
            root.addChildNode(bar)
            return { _, _, _ in
                bar.simdPosition = (grips[0].simdPosition + grips[1].simdPosition) / 2
            }
        case .singleBell, .bellPress:
            let bell = kettlebell()
            root.addChildNode(bell)
            bell.eulerAngles.y = .pi / 2
            return { _, arm, _ in
                bell.simdPosition = grips[0].simdPosition
                guard movement == .bellPress else { return }
                // Keep the handle across the palm and the mass against the back of the forearm.
                let up = simd_normalize(arm.wrist - arm.elbow)
                let handle = simd_normalize(simd_cross(up, arm.palm))
                let normal = simd_cross(handle, up)
                let axis = simd_normalize(up * 0.125 + normal * 0.146)
                bell.simdOrientation = simd_quatf(simd_float3x3(handle, axis, simd_cross(handle, axis)))
            }
        default:
            let grip = grips[movement == .contraHinge ? 1 : 0]
            root.addChildNode(grip)
            grip.addChildNode(MovementEquipment.dumbbell())
            return { _, _, _ in }
        }
    }

    private func kettlebell() -> SCNNode {
        let bell = SCNNode()
        func sphere(_ radius: CGFloat, at center: Point3) {
            let shape = SCNSphere(radius: radius)
            shape.materials = [Finish.steel.material()]
            let node = SCNNode(geometry: shape)
            node.simdPosition = center
            bell.addChildNode(node)
        }
        sphere(0.079, at: [0, -0.192, 0])
        bell.round(.rubber, 0.046, 0.012, at: [0, -0.259, 0], bevel: 0.002)
        bell.round(.steel, 0.016, 0.144).eulerAngles.z = .pi / 2
        for sign: Float in [-1, 1] {
            let corner = Point3(sign * 0.072, 0, 0)
            let horn = Point3(sign * 0.086, -0.035, 0)
            sphere(0.016, at: corner)
            sphere(0.016, at: horn)
            bell.round(.steel, 0.016, 1).span(corner, horn)
            bell.round(.steel, 0.016, 1).span(horn, [sign * 0.047, -0.16, 0])
        }
        return bell.flattenedClone()
    }
}
