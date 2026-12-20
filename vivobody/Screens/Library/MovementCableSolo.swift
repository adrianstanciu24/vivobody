import SceneKit

struct MovementCableSolo: MovementRecipe {
    let movement: Demonstration

    var camera: (target: Point3, height: Float, width: Float, elevation: Float, angle: Double) {
        switch movement {
        case .soloChest: ([0.34, 0.93, 0.04], 1.08, 1.12, 0.17, 1.04)
        case .soloOverhead: ([0, 1.06, -0.34], 1.21, 1.02, 0.075, 1.14)
        case .soloLat: ([0, 1.01, 0.12], 1.16, 0.82, 0.09, 0.78)
        case .soloRaise: ([-0.04, 0.94, 0.11], 1.09, 1.11, 0.11, 0.16)
        default: ([0, 1.06, 0.48], 1.24, 0.94, 0.13, 1.08)
        }
    }

    func legs(_ j: MovementJoints, _: Float, other: Bool) -> MovementJoints.Legs {
        switch movement {
        case .soloChest: j.splitStance(front: other)
        case .soloLat: j.legs(.latPulldown, 0)
        default: j.stance(width: 0.14, shin: 0, thigh: 0, depth: 0, lean: 0)
        }
    }

    func openHand(other: Bool) -> Bool {
        other
    }

    func arm(_ j: MovementJoints, _ t: Float, legs: MovementJoints.Legs, other: Bool) -> MovementJoints.Arm {
        let origin = legs.torsoPoint(j.shoulder - j.hip)
        let inward = Point3(-1, 0, 0)
        func hinge(_ upper: Point3, _ lower: Point3, palm: Point3) -> MovementJoints.Arm {
            let elbow = origin + upper * simd_distance(j.shoulder, j.elbow)
            let wrist = elbow + lower * simd_distance(j.elbow, j.wrist)
            return .init(shoulder: origin, elbow: elbow, wrist: wrist, palm: palm)
        }
        if other {
            return hinge(simd_normalize([0.21, -1, 0.03]), simd_normalize([0.13, -1, 0.22]), palm: inward)
        }
        switch movement {
        case .soloChest:
            let shoulder = origin + Point3(0, 0, 0.036 * t)
            let start = Point3(0.20, -0.14, 0.15)
            let finish = simd_normalize(Point3(0, -0.16, 1)) * j.armLength
            var reach = simd_mix(start, finish, Point3(repeating: t))
            reach.x += 0.035 * sin(.pi * t)
            return j.anchoredArm(shoulder, shoulder + reach, pole: [0.61, -0.71, 0], palm: inward)
        case .soloLat:
            let top = simd_normalize(Point3(0.12, 1, 0.41)) * (j.armLength - 0.001)
            var reach = simd_mix(top, Point3(0.065, -0.104, 0.22), Point3(repeating: t))
            reach.z += 0.042 * sin(.pi * t)
            return j.anchoredArm(origin, origin + reach, pole: [0.33, -1, -0.32], palm: inward)
        case .soloRaise:
            // A slight forward bend keeps the cross-body cable in front of both thighs.
            let angle = 0.14 + (.pi / 2 - 0.14) * t
            let side = Point3(sin(angle), -cos(angle), 0)
            let pitch = 0.24 - 0.15 * t
            let upper = side * cos(pitch) + Point3(0, 0, sin(pitch))
            let lower = side * cos(pitch + 0.19) + Point3(0, 0, sin(pitch + 0.19))
            return hinge(upper, lower, palm: [side.y, -side.x, 0])
        case .soloOverhead:
            let pitch: Float = 0.16
            let angle = pitch - .pi / 2 * (1 - t)
            return hinge([0, cos(pitch), sin(pitch)], [0, cos(angle), sin(angle)],
                         palm: [0, -sin(angle), cos(angle)])
        default:
            let down = simd_normalize(Point3(0.20, -1, 0))
            let front = Point3(0, 0, 1)
            let pitch: Float = 0.26
            let angle = pitch + .pi / 2 * (1 - t)
            let upper = down * cos(pitch) + front * sin(pitch)
            let lower = down * cos(angle) + front * sin(angle)
            let palm = front * cos(angle) - down * sin(angle)
            return hinge(upper, lower, palm: movement == .soloReverse ? palm : -palm)
        }
    }

    private var outlet: Point3 {
        switch movement {
        case .soloChest: [1.03, 1.32, -0.18]
        case .soloOverhead: [0.18, 1.15, -0.89]
        case .soloLat: [0.22, 1.97, 0.21]
        case .soloRaise: [-0.58, 0.89, 0.38]
        default: [0.26, 2.04, 0.94]
        }
    }

    func install(_ root: SCNNode, grips: [SCNNode]) -> MovementDrive {
        let anchor = outlet
        let fixed = SCNNode()
        if movement == .soloLat {
            installSeat(fixed, anchor)
            root.addChildNode(fixed.flattenedClone())
        } else {
            installTower(root, anchor)
        }
        let grip = grips[0]
        root.addChildNode(grip)
        grip.round(.rubber, 0.016, 0.158)
        let ends = [Float(-0.082), 0.082].map { y in
            let end = Point3(0, y, 0)
            grip.round(.nickel, 0.019, 0.014, at: end)
            return (end, root.round(.steel, 0.008, 1, sides: 12))
        }
        let cable = root.round(.nickel, 0.0045, 1, sides: 12)
        let collar = root.round(.steel, 0.017, 0.042)
        let length: Float = movement == .soloChest || movement == .soloRaise ? 0.19 : 0.14
        return { _, _, _ in
            let center = grip.simdPosition
            let joint = center + simd_normalize(anchor - center) * length
            for (end, strap) in ends {
                strap.span(center + grip.simdOrientation.act(end), joint)
            }
            cable.span(joint, anchor)
            collar.simdPosition = joint
            collar.simdOrientation = cable.simdOrientation
        }
    }

    private func installTower(_ root: SCNNode, _ anchor: Point3) {
        let tower = SCNNode()
        let height = max(1.48, anchor.y + 0.12)
        tower.block(.rubber, [0.36, 0.05, 0.26], [0, 0.025, -0.19])
        tower.block(.steel, [0.082, height, 0.082], [0, height / 2, -0.19])
        tower.block(.steel, [0.066, 0.064, 0.15], [0, anchor.y, -0.12])
        pulley(tower, [0, anchor.y, -0.053])
        // Flatten in pulley-local space so batching cannot discard the tower transform.
        let mount = tower.flattenedClone()
        mount.simdPosition = [anchor.x, 0, anchor.z]
        mount.eulerAngles.y = switch movement {
        case .soloChest: -1.01
        case .soloRaise: 1.83
        case .soloOverhead: 0
        default: .pi
        }
        root.addChildNode(mount)
    }

    private func installSeat(_ fixed: SCNNode, _ anchor: Point3) {
        fixed.addChildNode(MovementEquipment.seat(.overheadExtension))
        fixed.block(.steel, [0.08, 0.05, 0.84], [0, 0.025, 0.05])
        fixed.block(.steel, [0.044, 0.65, 0.044], [0, 0.325, 0.28])
        fixed.round(.padding, 0.064, 0.55, at: [0, 0.67, 0.28]).eulerAngles.z = .pi / 2
        let height = anchor.y + 0.055
        fixed.block(.steel, [0.074, height, 0.074], [0, height / 2, -0.33])
        fixed.block(.steel, [0.076, 0.06, 0.60], [0, height, -0.06])
        fixed.block(.steel, [0.25, 0.06, 0.064], [0.11, height, anchor.z])
        pulley(fixed, anchor + Point3(0, 0.053, 0))
    }

    private func pulley(_ fixed: SCNNode, _ hub: Point3) {
        fixed.round(.steel, 0.059, 0.068, at: hub).eulerAngles.z = .pi / 2
        fixed.round(.nickel, 0.041, 0.072, at: hub).eulerAngles.z = .pi / 2
        fixed.round(.rubber, 0.016, 0.081, at: hub, sides: 6).eulerAngles.z = .pi / 2
    }
}
