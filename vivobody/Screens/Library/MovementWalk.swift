import SceneKit

struct MovementWalk: MovementRecipe {
    let movement: Demonstration

    private var carry: Bool {
        movement == .farmerCarry || movement == .suitcaseCarry
    }

    private var step: Float {
        movement == .ankleWalk ? 0.30 : 0.24
    }

    var camera: (target: Point3, height: Float, width: Float, elevation: Float, angle: Double) {
        ([0, 0.89, 0.04], 1.05, 0.71, 0.11, carry ? 0.84 : 0.27)
    }

    func legs(_ j: MovementJoints, _ t: Float, other: Bool) -> MovementJoints.Legs {
        if carry {
            let cycle = (t + (other ? 1 : 0)).truncatingRemainder(dividingBy: 2)
            let swing = max(0, cycle - 1)
            let advance = swing * swing * (3 - 2 * swing)
            let z = 0.255 - 0.51 * cycle + 1.02 * advance
            let rise = sin(.pi * swing)
            let pitch = 0.22 * sin(2 * .pi * swing)
            let foot = Point3(0.094, j.ankle.y + 0.094 * rise, z)
            let height = 0.883 + 0.037 * pow(sin(.pi * cycle), 2)
            return j.supportedLeg([j.hip.x, height, 0], foot: foot, pitch: 0, roll: pitch)
        }
        let deep = movement == .ankleWalk
        let base: Float = deep ? 0.15 : 0.13
        let travel = min(1, max(0, 2 * t - (other ? 1 : 0)))
        let sign: Float = other ? -1 : 1
        let offset = step * (travel - 0.5) * sign
        let foot = Point3(base + offset, j.ankle.y + 0.042 * sin(.pi * travel), 0)
        let hip = Point3(j.hip.x + sign * step * (t - 0.5), deep ? 0.75 : 0.847, deep ? -0.16 : -0.09)
        return j.supportedLeg(hip, foot: foot, pitch: deep ? 0.41 : 0.16)
    }

    func arm(_ j: MovementJoints, _ t: Float, legs: MovementJoints.Legs, other: Bool) -> MovementJoints.Arm {
        if carry {
            let origin = legs.torsoPoint(j.shoulder - j.hip)
            let swing = (other ? 1 : Float(-1)) * cos(.pi * t)
            let reach = swing * (other && movement == .suitcaseCarry ? 0.37 : 0.094)
            let axis = simd_normalize(Point3(0.17, -1, reach))
            return .init(shoulder: origin, elbow: origin + axis * simd_distance(j.shoulder, j.elbow),
                         wrist: origin + axis * j.armLength, palm: simd_normalize(Point3(-1, -0.17, 0)))
        }
        let stance = other ? self.legs(j, t, other: true) : legs
        let origin = stance.torsoPoint(j.shoulder - j.hip)
        let target = origin + stance.trunk.act(Point3(-0.12, -0.106, 0.31))
        return j.anchoredArm(origin, target, pole: [0.3, -1, 0], palm: [-1, 0, 0])
    }

    func openHand(other: Bool) -> Bool {
        other && movement == .suitcaseCarry
    }

    func install(_ root: SCNNode, grips: [SCNNode]) -> MovementDrive {
        if carry {
            for grip in grips.prefix(movement == .farmerCarry ? 2 : 1) {
                root.addChildNode(grip)
                grip.addChildNode(MovementEquipment.dumbbell())
            }
            let marks = (-4 ... 4).map { _ in root.block(.steel, [0.76, 0.005, 0.014], .zero) }
            return { _, _, t in
                for (i, mark) in marks.enumerated() {
                    let z = (Float(i - 4) - t) * 0.51
                    mark.simdPosition.z = z
                    mark.opacity = CGFloat(simd_clamp((1.01 - abs(z)) * 3, 0, 1))
                }
            }
        }
        let band = SCNNode()
        root.addChildNode(band)
        let low = movement == .ankleWalk
        let radius: Float = low ? 0.046 : 0.079
        let sides = [-1, 1].map { _ in band.block(.steel, [1, 0.045, 0.009], .zero) }
        let ends = [-1, 1].map { _ in band.round(.steel, CGFloat(radius), 0.045) }
        return { _, _, _ in
            let line = grips[0].simdPosition - grips[1].simdPosition
            let width = simd_length(line)
            band.simdPosition = (grips[0].simdPosition + grips[1].simdPosition) / 2
            band.simdOrientation = simd_quatf(from: [1, 0, 0], to: line / width)
            for i in 0 ... 1 {
                let sign: Float = i == 0 ? 1 : -1
                sides[i].simdScale.x = width
                sides[i].simdPosition.z = sign * radius
                ends[i].simdPosition.x = sign * width / 2
            }
        }
    }
}
