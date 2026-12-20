import SceneKit

struct MovementGroundHip: MovementRecipe {
    let movement: Demonstration

    var camera: (target: Point3, height: Float, width: Float, elevation: Float, angle: Double) {
        switch movement {
        case .bandAnkle: ([0, 0.70, 0.24], 0.81, 0.67, 0.12, 1.04)
        case .hydrant: ([0.09, 0.35, 0.09], 0.60, 0.92, 0.32, 2.42)
        case .sideAbduct: ([0, 0.39, 0], 0.56, 1.14, 0.19, 0.22)
        case .tableExtend: ([0, 0.68, 0.13], 0.79, 0.92, 0.17, 1.94)
        default: ([0, 0.55, -0.03], 0.74, 1.04, 0.20, 1.94)
        }
    }

    private func pitch(_ angle: Float) -> simd_quatf {
        simd_quatf(angle: angle, axis: [1, 0, 0])
    }

    private var incline: Float {
        .pi / 12
    }

    private var hipHeight: Float {
        movement == .tableExtend ? 0.906 : 0.78
    }

    func legs(_ j: MovementJoints, _ t: Float, other: Bool) -> MovementJoints.Legs {
        let thigh = simd_distance(j.hip, j.knee)
        let shin = simd_distance(j.knee, j.ankle)
        let lift: Float = other ? 0 : t
        switch movement {
        case .bandAnkle:
            let foot = Point3(0.15, other ? j.ankle.y : 0.089, 0.48)
            return j.supportedLeg([j.hip.x, 0.54, 0], foot: foot, pitch: -0.08, roll: -0.33 * lift)
        case .hydrant:
            let hip = Point3(j.hip.x, thigh + 0.054, 0)
            let angle = 0.99 * lift
            let knee = hip + Point3(sin(angle), -cos(angle), 0) * thigh
            let ankle = knee + Point3(0, sin(0.07), -cos(0.07)) * shin
            let offset = j.shoulder - j.hip
            let rise = j.armLength + 0.027 - hip.y
            let lean = acos(rise / hypot(offset.y, offset.z)) - atan2(offset.z, offset.y)
            return .init(hip: hip, knee: knee, ankle: ankle, trunk: pitch(lean), footPitch: 2.56)
        case .sideAbduct:
            let hip = Point3(j.hip.x, 0, 0)
            let angle: Float = other ? 0.015 : -0.19 + 0.78 * lift
            let direction = Point3(sin(angle), -cos(angle), 0)
            let knee = hip + direction * thigh
            return .init(hip: hip, knee: knee, ankle: knee + direction * shin,
                         trunk: simd_quatf(angle: -0.065, axis: [0, 0, 1]), footYaw: -0.22, footRoll: angle)
        default:
            let table = movement == .tableExtend
            let hip = Point3(j.hip.x, hipHeight, 0)
            let angle: Float = table ? (other ? -5 * incline : (-30 + 35 * lift) * .pi / 180) : -incline
            let bend: Float = table ? (other ? 0 : .pi / 2) : .pi / 2 * lift
            let knee = hip + Point3(0, sin(angle), -cos(angle)) * thigh
            let ankle = knee + Point3(0, sin(angle + bend), -cos(angle + bend)) * shin
            return .init(hip: hip, knee: knee, ankle: ankle, trunk: pitch(.pi / 2 + (table ? 0 : incline)),
                         footPitch: table && other ? 0 : .pi / 2 + angle + bend)
        }
    }

    func arm(_ j: MovementJoints, _: Float, legs: MovementJoints.Legs, other: Bool) -> MovementJoints.Arm {
        let shoulder = legs.torsoPoint(j.shoulder - j.hip)
        switch movement {
        case .bandAnkle:
            return j.anchoredArm(shoulder, [0.155, 0.638, 0.205], pole: [0.4, 0, -1], palm: [0, -1, 0])
        case .hydrant:
            return j.arm(.highPlank, 0, legs: legs)
        case .sideAbduct:
            if other {
                let origin = legs.torsoPoint([-j.shoulder.x - j.hip.x, j.shoulder.y - j.hip.y, j.shoulder.z - j.hip.z])
                return j.anchoredArm(origin * Point3(-1, 1, 1), [0.16, 0.984, 0.107],
                                     pole: [0, 0, -1], palm: [-1, 0, 0])
            }
            return j.anchoredArm(shoulder, [0.20, 0.13, 0.024], pole: [1, 0, -0.55], palm: [-1, 0, 0])
        case .tableExtend:
            return j.anchoredArm(shoulder, [0.264, 0.547, 0.695], pole: [1, 0, -0.65], palm: [-1, 0, 0])
        default:
            return j.anchoredArm(shoulder, [0.291, 0.435, 0.735], pole: [0.7, 0, -1], palm: [0, -1, 0])
        }
    }

    func openHand(other _: Bool) -> Bool {
        movement != .proneCurl
    }

    func fingers(_ forearm: Point3, other: Bool) -> Point3 {
        switch movement {
        case .hydrant, .bandAnkle, .proneCurl: [0, 0, 1]
        case .sideAbduct: other ? forearm : [0, -1, 0]
        default: forearm
        }
    }

    func install(_ root: SCNNode, grips _: [SCNNode]) -> MovementDrive {
        switch movement {
        case .bandAnkle: return ankleBoard(root)
        case .hydrant: return thighBand(root)
        case .sideAbduct:
            // Roll the complete skeleton so the mirrored limbs and both soles share the same lateral axis.
            let body = root.childNode(withName: "bodyPivot", recursively: false)
            body?.simdOrientation = simd_quatf(angle: .pi / 2, axis: [0, 0, 1])
            body?.simdPosition = [0.08, 0.197, 0]
            root.block(.padding, [2.19, 0.016, 0.65], [0, 0.008, 0])
            return { _, _, _ in }
        default: return proneSupport(root)
        }
    }

    private func strap(_ root: SCNNode, width: Float) -> SCNNode {
        let node = root.block(.rubber, [0.007, 1, width], .zero, bevel: 0.002)
        node.geometry?.firstMaterial?.diffuse.contents = UIColor(red: 0.13, green: 0.54, blue: 0.49, alpha: 1)
        return node
    }

    private func ankleBoard(_ root: SCNNode) -> MovementDrive {
        root.addChildNode(MovementEquipment.seat(.overheadExtension))
        root.block(.steel, [0.24, 0.025, 0.38], [0.19, 0.013, 0.56])
        root.block(.rubber, [0.235, 0.006, 0.375], [0.19, 0.028, 0.56])
        for x: Float in [0.094, 0.286] {
            root.block(.steel, [0.015, 0.092, 0.024], [x, 0.073, 0.67])
            root.block(.nickel, [0.02, 0.014, 0.036], [x, 0.035, 0.604])
        }
        root.round(.padding, 0.012, 0.21, at: [0.19, 0.124, 0.67]).eulerAngles.z = .pi / 2
        let band = (0 ..< 3).map { _ in strap(root, width: 0.029) }
        return { legs, _, _ in
            let center = legs.ankle + pitch(legs.footPitch).act([0.045, -0.011, 0.117])
            let left = center - Point3(0.054, 0, 0)
            let right = center + Point3(0.054, 0, 0)
            band[0].span([0.094, 0.04, 0.604], left)
            band[1].span(left, right)
            band[2].span(right, [0.286, 0.04, 0.604])
        }
    }

    private func thighBand(_ root: SCNNode) -> MovementDrive {
        root.block(.padding, [0.84, 0.014, 1.54], [0, -0.007, 0.063])
        let band = SCNNode()
        root.addChildNode(band)
        let radius: Float = 0.061
        let rails = [strap(band, width: 0.043), strap(band, width: 0.043)]
        let ends = [SCNNode(), SCNNode()]
        for (index, end) in ends.enumerated() {
            band.addChildNode(end)
            let sign: Float = index == 0 ? -1 : 1
            func point(_ i: Int) -> Point3 {
                let a = Float(i) * .pi / 12
                return Point3(sign * sin(a), cos(a), 0) * radius
            }
            for i in 0 ..< 12 {
                strap(end, width: 0.043).span(point(i), point(i + 1))
            }
        }
        return { legs, _, _ in
            let support = Point3(-legs.hip.x, 0.134, 0.008)
            let working = legs.knee + simd_normalize(legs.hip - legs.knee) * 0.08 + Point3(0, 0, 0.008)
            let delta = working - support
            band.simdPosition = support
            band.simdOrientation = simd_quatf(angle: atan2(delta.y, delta.x), axis: [0, 0, 1]) * pitch(.pi / 2)
            let length = simd_length(delta)
            ends[1].simdPosition.x = length
            for (i, rail) in rails.enumerated() {
                let y = i == 0 ? radius : -radius
                rail.span([0, y, 0], [length, y, 0])
            }
        }
    }

    private func proneSupport(_ root: SCNNode) -> MovementDrive {
        let table = movement == .tableExtend
        let pad = SCNNode()
        pad.simdPosition.y = hipHeight
        pad.simdOrientation = pitch(table ? 0 : incline)
        root.addChildNode(pad)
        let edge: Float = table ? 0.043 : -0.02
        pad.block(.padding, [0.398, 0.073, 0.60 - edge], [0, -0.143, (0.60 + edge) / 2], bevel: 0.027)
        pad.block(.steel, [0.36, 0.038, 0.57 - edge], [0, -0.196, (0.60 + edge) / 2])
        for z: Float in [0.052, 0.51] {
            let top = pad.simdPosition + pad.simdOrientation.act([0, -0.195, z])
            root.block(.steel, [0.54, 0.055, 0.081], [0, 0.028, top.z])
            root.round(.steel, 0.044, 1).span([0, 0.04, top.z], top)
        }
        if table {
            return { _, _, _ in }
        }
        let thigh = SCNNode()
        thigh.simdPosition.y = hipHeight
        thigh.simdOrientation = pitch(-incline)
        root.addChildNode(thigh)
        thigh.block(.padding, [0.398, 0.075, 0.39], [0, -0.112, -0.197], bevel: 0.025)
        thigh.block(.steel, [0.365, 0.042, 0.365], [0, -0.169, -0.194])
        pad.block(.rubber, [0.324, 0.013, 0.09], [0, 0.124, 0.045])
        for sign: Float in [-1, 1] {
            let x = sign * 0.20
            pad.round(.steel, 0.021, 1).span([0, -0.194, 0.54], [x, -0.194, 0.54])
            pad.block(.rubber, [0.017, 0.211, 0.09], [x, -0.04, 0.045])
            pad.block(.rubber, [0.014, 0.08, 0.09], [sign * 0.18, 0.093, 0.045]).eulerAngles.z = sign * 0.57
            root.round(.steel, 0.018, 1).span([x, 0.451, 0.47], [x, 0.405, 0.813])
            root.round(.rubber, 0.019, 0.175, at: [sign * 0.285, 0.405, 0.813]).eulerAngles.z = .pi / 2
        }
        let pivot = SCNNode()
        root.addChildNode(pivot)
        pivot.round(.steel, 0.027, 1).span([0.153, -0.158, 0.121], [0.269, 0, 0])
        pivot.round(.nickel, 0.051, 0.091, at: [0.271, 0, 0]).eulerAngles.z = .pi / 2
        let lever = SCNNode()
        pivot.addChildNode(lever)
        lever.round(.steel, 0.022, 1).span([0.312, 0, 0], [0.312, 0.097, -0.33])
        lever.round(.nickel, 0.018, 0.31, at: [0.17, 0.097, -0.33]).eulerAngles.z = .pi / 2
        lever.round(.padding, 0.054, 0.174, at: [0.11, 0.097, -0.33]).eulerAngles.z = .pi / 2
        lever.round(.nickel, 0.023, 0.17, at: [0.397, 0.046, -0.16]).eulerAngles.z = .pi / 2
        lever.round(.rubber, 0.114, 0.043, at: [0.379, 0.046, -0.16]).eulerAngles.z = .pi / 2
        lever.round(.steel, 0.068, 0.046, at: [0.379, 0.046, -0.16]).eulerAngles.z = .pi / 2
        return { legs, _, t in
            pivot.simdPosition = [0, legs.knee.y, legs.knee.z]
            lever.simdOrientation = pitch(-incline + .pi / 2 * t)
        }
    }
}
