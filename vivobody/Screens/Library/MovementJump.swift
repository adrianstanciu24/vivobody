import SceneKit

struct MovementJump: MovementRecipe {
    let movement: Demonstration

    var camera: (target: Point3, height: Float, width: Float, elevation: Float, angle: Double) {
        switch movement {
        case .boxJump: ([0, 1.04, 0.27], 1.23, 0.93, 0.11, 1.11)
        case .jumpRope: ([0, 0.99, 0], 1.21, 1.09, 0.10, 0.81)
        case .skater, .skaterJump: ([0, 0.94, 0], 1.13, 1.09, 0.08, 0.26)
        case .pogoShuffle: ([0, 0.92, 0.02], 1.068, 0.72, 0.079, 1.06)
        default: ([0, 0.966, 0], 1.116, 0.61, 0.08, 0.67)
        }
    }

    private let box: Float = 0.28
    private let distance: Float = 0.567

    private func cycle(_ t: Float) -> Float {
        (t * 4).truncatingRemainder(dividingBy: 1)
    }

    func legs(_ j: MovementJoints, _ t: Float, other: Bool) -> MovementJoints.Legs {
        switch movement {
        case .boxJump: return boxLeg(j, t, other: other)
        case .skater, .skaterJump: return skate(j, t, other: other)
        case .pogoShuffle:
            let f = (cycle(t) + (other ? 0.5 : 0)).truncatingRemainder(dividingBy: 1)
            let swing = j.smooth(f, 0.41, 1)
            let rise = 0.064 * sin(.pi * swing)
            let travel = 0.34 * (0.205 - f + swing)
            let foot = Point3(0.114, 0.105 + rise, travel)
            let hip = Point3(j.hip.x, 0.916 + 0.028 * pow(sin(2 * .pi * f), 2), 0)
            return j.supportedLeg(hip, foot: foot, pitch: 0.035, roll: 0.18)
        default:
            let rope = movement == .jumpRope
            let f = cycle(t)
            let airborne = simd_clamp((f - 0.18) / 0.78, 0, 1)
            let lift = 4 * airborne * (1 - airborne)
            let load = 1 - j.smooth(f, 0.01, 0.18) + j.smooth(f, 0.93, 1)
            let height = (rope ? 0.093 : 0.178) * lift
            let angle: Float = rope ? 0.18 - 0.14 * lift : 0.28 - 0.52 * lift
            let base = j.stance(width: rope ? 0.063 : 0.121, shin: 20, thigh: -20, depth: load * (rope ? 0.57 : 0.33), lean: 0.14, upright: 1)
            let offset = Point3(0, height + (rope ? 0.036 : 0.056), 0)
            return .init(hip: base.hip + offset, knee: base.knee + offset, ankle: base.ankle + offset,
                         trunk: base.trunk, footPitch: angle)
        }
    }

    private func boxLeg(_ j: MovementJoints, _ t: Float, other: Bool) -> MovementJoints.Legs {
        func ease(_ a: Float, _ b: Float) -> Float {
            j.smooth(t, a, b)
        }
        let dip = ease(0.015, 0.14) - ease(0.14, 0.209)
        let land = ease(0.266, 0.337) - ease(0.345, 0.455)
        let flight = simd_clamp((t - 0.206) / 0.102, 0, 1)
        let rise = box * flight + 0.92 * flight * (1 - flight)
        let up = ease(0.206, 0.308)
        let stance = j.stance(width: 0.13, shin: 29, thigh: -57, depth: 0.68 * dip + 0.74 * land, lean: 0.61)
        if t <= 0.68 {
            let shift = Point3(0, rise, distance * up)
            return .init(hip: stance.hip + shift, knee: stance.knee + shift, ankle: stance.ankle + shift,
                         trunk: stance.trunk, footPitch: 0.18 * sin(.pi * flight))
        }
        let swing = other ? ease(0.69, 0.85) : ease(0.842, 0.993)
        let travel = other ? ease(0.69, 0.785) : ease(0.887, 0.992)
        let lower = other ? ease(0.766, 0.85) : ease(0.945, 0.993)
        let ankle = stance.ankle + Point3(0, box * (1 - lower) + 0.083 * sin(.pi * swing), distance * (1 - travel))
        let shift = ease(0.718, 0.949)
        let z = stance.hip.z + distance * (1 - shift)
        let reach = simd_distance(j.hip, j.knee) + simd_distance(j.knee, j.ankle)
        let remaining = stance.ankle.z - z
        let floorLimit = j.ankle.y + sqrt(max(0, reach * reach - remaining * remaining))
        let top = stance.hip.y + box
        let y = top + (floorLimit - top) * ease(0.731, 0.85)
        return j.supportedLeg([j.hip.x, y, z], foot: ankle, pitch: 0.21 * sin(.pi * shift))
    }

    private func skate(_ j: MovementJoints, _ t: Float, other: Bool) -> MovementJoints.Legs {
        let jump = movement == .skaterJump
        let phase = abs(t)
        let sign: Float = other ? -1 : 1
        let side: Float = t.sign == .minus ? -1 : 1
        let receiving = sign == side
        let move = j.smooth(phase, 0.12, jump ? 0.38 : 0.55)
        let arc = sin(.pi * move)
        let vertical = jump ? j.smooth(phase, 0.50, 0.70) : 0
        let split = jump ? j.smooth(phase, 0.53, 0.69) - j.smooth(phase, 0.79, 0.99) : 0
        let rebound = jump ? j.smooth(phase, 0.412, 0.50) - j.smooth(phase, 0.62, 0.748) : 0
        let travel = side * (move - 0.5) * 0.84
        let shift = sign * travel
        let free = receiving ? 1 - move : move * (1 - split)
        let rise = 0.134 * arc + 0.18 * sin(.pi * vertical)
        let y = 0.794 + 0.109 * arc + 0.108 * rebound + rise - 0.071 * split
        let hip = Point3(j.hip.x + shift, y, -0.135 * (1 - rebound))
        let x = shift + 0.065 + 0.084 * arc
        let z = -0.36 * free + (receiving ? 0.223 : -0.324) * split
        let foot = Point3(x, j.ankle.y + rise + 0.196 * free + (receiving ? 0 : 0.093) * split, z)
        let pitch = 0.71 * free + (receiving ? 0 : 0.46) * split
        return j.supportedLeg(hip, foot: foot, pitch: 0.40 - 0.28 * rebound, roll: pitch)
    }

    func arm(_ j: MovementJoints, _ t: Float, legs: MovementJoints.Legs, other: Bool) -> MovementJoints.Arm {
        let mirror = Point3(other ? -1 : 1, 1, 1)
        let origin = legs.torsoPoint(j.shoulder * mirror - j.hip) * mirror
        switch movement {
        case .pogoShuffle, .pogos:
            return j.anchoredArm(origin, legs.hip + Point3(0.069, 0.112, 0.04), pole: [1, 0, -0.48], palm: [-1, 0, 0])
        case .jumpRope:
            let angle = ropeAngle(t)
            let wrist = origin + Point3(0.151, -0.417 + 0.041 * cos(angle), 0.132 + 0.041 * sin(angle))
            return j.anchoredArm(origin, wrist, pole: [0.09, 0, -1], palm: [-1, 0, 0])
        default:
            let angle: Float
            if movement == .boxJump {
                angle = -0.81 * j.smooth(t, 0, 0.14) + 2.81 * j.smooth(t, 0.14, 0.237) - 2 * j.smooth(t, 0.27, 0.48)
            } else {
                let move = j.smooth(abs(t), 0.12, movement == .skater ? 0.55 : 0.38)
                let side: Float = (other == (t.sign == .minus)) ? 1 : -1
                let swing: Float = movement == .skaterJump ? 1.63 * (j.smooth(abs(t), 0.41, 0.55) - j.smooth(abs(t), 0.63, 0.83)) : 0
                angle = 0.13 + side * (1 - 2 * move) * 0.69 + swing
            }
            let upper = simd_normalize(Point3(0.19, -cos(angle), sin(angle)))
            let lower = simd_normalize(Point3(0.05, -cos(angle + 0.36), sin(angle + 0.36)))
            let elbow = origin + upper * simd_distance(j.shoulder, j.elbow)
            return .init(shoulder: origin, elbow: elbow, wrist: elbow + lower * simd_distance(j.elbow, j.wrist), palm: [-1, 0, 0])
        }
    }

    func openHand(other _: Bool) -> Bool {
        movement != .jumpRope
    }

    private func ropeAngle(_ t: Float) -> Float {
        2 * .pi * (cycle(t) - 0.07)
    }

    func install(_ root: SCNNode, grips: [SCNNode]) -> MovementDrive {
        switch movement {
        case .boxJump:
            root.block(.steel, [0.73, box, 0.49], [0, box / 2, distance], bevel: 0.018)
            root.block(.rubber, [0.732, 0.014, 0.49], [0, box - 0.007, distance])
        case .pogoShuffle:
            let marks = (0 ..< 9).map { _ in root.block(.steel, [0.65, 0.005, 0.016], .zero) }
            return { _, _, t in
                for (i, mark) in marks.enumerated() {
                    let z = (Float(i - 4) - self.cycle(t)) * 0.34
                    mark.simdPosition.z = z
                    mark.opacity = CGFloat(simd_clamp((1.02 - abs(z)) * 3, 0, 1))
                }
            }
        case .jumpRope:
            for grip in grips {
                root.addChildNode(grip)
                grip.round(.rubber, 0.016, 0.157)
            }
            let spans = (0 ..< 32).map { _ in root.round(.nickel, 0.005, 1, sides: 8) }
            return { _, _, t in
                let angle = self.ropeAngle(t)
                let axis = Point3(0, cos(angle), sin(angle))
                let start = grips[0].simdPosition
                let end = grips[1].simdPosition
                let length = min(1.045, start.y - 0.037)
                var last = start
                for (i, span) in spans.enumerated() {
                    let f = Float(i + 1) / Float(spans.count)
                    let point = simd_mix(start, end, Point3(repeating: f)) + axis * (length * sin(.pi * f))
                    span.span(last, point)
                    last = point
                }
            }
        default: break
        }
        return { _, _, _ in }
    }
}
