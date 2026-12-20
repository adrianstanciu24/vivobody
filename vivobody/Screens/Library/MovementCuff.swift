import SceneKit

struct MovementCuff: MovementRecipe {
    let movement: Demonstration

    var camera: (target: Point3, height: Float, width: Float, elevation: Float, angle: Double) {
        switch movement {
        case .cuffAbduct: ([-0.09, 0.90, 0], 1.04, 1.00, 0.09, 0.26)
        case .bandAdduct: ([0.19, 0.90, 0], 1.05, 1.00, 0.13, 0.48)
        case .cuffAdduct: ([0.20, 0.90, 0.08], 1.07, 0.84, 0.13, -0.47)
        case .cuffExtend: ([0, 0.90, 0.11], 1.05, 0.80, 0.08, 1.24)
        default: ([0, 0.90, 0.09], 1.06, 1.04, 0.09, 1.21)
        }
    }

    func legs(_ j: MovementJoints, _ t: Float, other: Bool) -> MovementJoints.Legs {
        let thigh = simd_distance(j.hip, j.knee)
        let shin = simd_distance(j.knee, j.ankle)
        let length = thigh + shin
        let drop: Float = movement == .cuffAdduct ? 0.013 : 0.004
        let hip = Point3(j.hip.x, j.ankle.y + length - drop, 0)
        let stance = Point3(0.065, j.ankle.y, movement == .bandAdduct ? 0 : -0.055)
        if other {
            var leg = j.supportedLeg(hip, foot: stance, pitch: 0)
            leg.footYaw = -0.24
            return leg
        }

        let trunk = simd_quatf(angle: 0, axis: [1, 0, 0])
        if movement == .cuffExtend || movement == .cuffFlex {
            let extend = movement == .cuffExtend
            let angle: Float = extend ? -0.32 * t : 0.13 + (.pi / 2 - 0.13) * t
            let lower = extend ? angle - 0.27 : angle
            let knee = hip + Point3(0, -cos(angle), sin(angle)) * thigh
            let ankle = knee + Point3(0, -cos(lower), sin(lower)) * shin
            return .init(hip: hip, knee: knee, ankle: ankle, trunk: trunk,
                         footPitch: extend ? 0.26 * t : -0.86 * angle, footYaw: -0.24)
        }

        // A fixed sagittal offset clears the planted foot without turning the sweep into a kick.
        let (z, start, end): (Float, Float, Float) = switch movement {
        case .bandAdduct: (-0.14, 0.59, 0.12 - stance.x)
        case .cuffAdduct: (0.235, 0.51, -stance.x)
        default: (0.045, 0.23, 0.65)
        }
        let radius = sqrt(length * length - z * z)
        let from = asin((start - hip.x) / radius)
        let angle = from + (asin((end - hip.x) / radius) - from) * t
        let offset = Point3(radius * sin(angle), -radius * cos(angle), z)
        return .init(hip: hip, knee: hip + offset * (thigh / length), ankle: hip + offset,
                     trunk: trunk, footYaw: -0.24, footRoll: angle)
    }

    func openHand(other: Bool) -> Bool {
        switch movement {
        case .cuffAbduct: true
        case .cuffAdduct: other
        case .cuffFlex: !other
        default: false
        }
    }

    func arm(_ j: MovementJoints, _: Float, legs: MovementJoints.Legs, other: Bool) -> MovementJoints.Arm {
        if openHand(other: other) {
            return j.arm(.walkingLunge, 0, legs: legs)
        }
        let shoulder = legs.torsoPoint(j.shoulder - j.hip)
        if movement == .cuffAdduct || movement == .cuffFlex {
            return j.anchoredArm(shoulder, [0.55, 1.22, 0.105], pole: [0, -1, 0.42], palm: [0, 0, 1])
        }
        let wrist: Point3 = movement == .cuffExtend ? [0.23, 1.075, 0.255] : [0.23, 1.19, 0.355]
        return j.anchoredArm(shoulder, wrist, pole: [0.36, -1, 0], palm: [0, -1, 0])
    }

    func fingers(_ forearm: Point3, other: Bool) -> Point3 {
        if openHand(other: other) {
            return forearm
        }
        return movement == .cuffAdduct || movement == .cuffFlex ? [1, 0, 0] : [0, 0, 1]
    }

    func install(_ root: SCNNode, grips: [SCNNode]) -> MovementDrive {
        let outlet: Point3 = switch movement {
        case .cuffAbduct: [-0.66, 0.15, 0.22]
        case .cuffAdduct: [0.69, 0.15, 0.235]
        case .bandAdduct: [0.89, 0.15, -0.14]
        case .cuffExtend: [0.11, 0.15, 0.57]
        default: [0.11, 0.15, -0.68]
        }
        let band = movement == .bandAdduct
        let station = SCNNode()
        let post = installAnchor(station, outlet: outlet)
        root.addChildNode(station.flattenedClone())
        let brace = installSupport(root, grips: grips, post: post)
        let cuff = SCNNode()
        root.addChildNode(cuff)
        let wrap = cuff.round(.padding, 0.043, band ? 0.039 : 0.072, bevel: 0.004)
        let line = root.round(.steel, 0.005, 1, sides: 12)
        if band {
            let elastic = Finish.rubber.material()
            elastic.diffuse.contents = UIColor(red: 0.13, green: 0.54, blue: 0.49, alpha: 1)
            wrap.geometry?.materials = [elastic]
            line.geometry?.materials = [elastic]
        } else {
            for sign: Float in [-1, 1] {
                cuff.round(.rubber, 0.044, 0.009, at: [0, sign * 0.027, 0])
            }
        }
        let clip = root.round(band ? .rubber : .nickel, 0.012, 0.038)
        return { legs, _, _ in
            brace()
            let up = simd_normalize(legs.knee - legs.ankle)
            let center = legs.ankle + up * 0.069
            cuff.simdPosition = center
            cuff.simdOrientation = simd_quatf(from: [0, 1, 0], to: up)
            let pull = outlet - center
            let radial = simd_normalize(pull - up * simd_dot(pull, up))
            let edge = center + radial * 0.042
            line.span(edge, outlet)
            if band {
                line.simdScale = [3.6, simd_distance(edge, outlet), 0.8]
            }
            clip.simdPosition = edge + simd_normalize(outlet - edge) * 0.015
            clip.simdOrientation = line.simdOrientation
        }
    }

    private func installAnchor(_ station: SCNNode, outlet: Point3) -> Point3 {
        let axis: Point3 = switch movement {
        case .cuffAbduct: [-1, 0, 0]
        case .cuffExtend: [0, 0, 1]
        case .cuffFlex: [0, 0, -1]
        default: [1, 0, 0]
        }
        let band = movement == .bandAdduct
        let post = outlet + axis * (band ? 0.045 : 0.15)
        let height: Float = band ? 0.32 : 1.46
        station.block(.rubber, [0.19, 0.04, 0.21], [post.x, 0.02, post.z])
        station.block(.steel, [0.078, height, 0.078], [post.x, height / 2, post.z])
        if band {
            station.round(.rubber, 0.057, 0.048, at: post)
        } else {
            station.round(.steel, 0.029, 1).span(post, outlet + axis * 0.05)
            let hub = outlet + axis * 0.052
            let axle = simd_cross(axis, Point3(0, 1, 0))
            let rotation = simd_quatf(from: [0, 1, 0], to: axle)
            station.round(.steel, 0.057, 0.059, at: hub).simdOrientation = rotation
            station.round(.nickel, 0.037, 0.064, at: hub).simdOrientation = rotation
            station.round(.rubber, 0.015, 0.074, at: hub, sides: 6).simdOrientation = rotation
        }
        return post
    }

    private func installSupport(_ root: SCNNode, grips: [SCNNode], post: Point3) -> () -> Void {
        if movement == .cuffAbduct {
            return {}
        }
        let link = root.round(.steel, 0.023, 1)
        if movement == .cuffAdduct || movement == .cuffFlex {
            let grip = grips[movement == .cuffAdduct ? 0 : 1]
            root.addChildNode(grip)
            grip.round(.rubber, 0.018, 0.22)
            let pillar = movement == .cuffAdduct ? post : Point3(-0.63, 0, 0.28)
            if movement == .cuffFlex {
                root.block(.rubber, [0.21, 0.04, 0.23], pillar + Point3(0, 0.02, 0))
                root.block(.steel, [0.06, 1.16, 0.06], pillar + Point3(0, 0.58, 0))
            }
            return {
                let base = grip.simdPosition - Point3(0, 0.103, 0)
                link.span(base, [pillar.x, base.y, pillar.z])
            }
        }
        let rail = root.round(.steel, 0.015, 1)
        for grip in grips {
            root.addChildNode(grip)
            grip.round(.rubber, 0.019, 0.16)
        }
        let band = movement == .bandAdduct
        let pillar = band ? Point3(-0.32, 0.025, 0.433) : post
        if band {
            root.block(.rubber, [0.28, 0.05, 0.26], pillar)
        }
        return {
            let left = grips[0].simdPosition
            let right = grips[1].simdPosition
            rail.span(left + Point3(0.095, 0, 0), right - Point3(0.095, 0, 0))
            let mount = Point3(pillar.x, left.y, left.z)
            link.span(mount, band ? pillar : [pillar.x, left.y, pillar.z])
        }
    }
}
