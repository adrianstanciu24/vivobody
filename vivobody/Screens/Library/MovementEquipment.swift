//
//  MovementEquipment.swift
//  vivobody
//
//  Builds training equipment and keeps handles, linkages and shared bars aligned to the rig.
//

import SceneKit

final class MovementEquipment {
    let grips = [SCNNode(), SCNNode()]
    private let arms: [PressArm]
    private var bar: SCNNode?
    private var cable: SCNNode?
    private static let outlet = Point3(0, 1.99, 0.68)

    init(_ movement: Demonstration, in root: SCNNode) {
        switch movement {
        case .squat, .pushUp:
            arms = []
        case .pullUp, .romanianDeadlift, .benchPress, .hipThrust:
            arms = []
            let shaft = Self.bar(loaded: movement != .pullUp)
            if movement == .hipThrust {
                shaft.round(.padding, 0.05, 0.42, bevel: 0.01)
                root.addChildNode(Self.support(rack: false))
            } else if movement == .benchPress {
                root.addChildNode(Self.support(rack: true))
            }
            shaft.eulerAngles.z = .pi / 2
            root.addChildNode(shaft)
            bar = shaft
        case .pushdown:
            arms = []
            root.addChildNode(Self.pulley())
            cable = root.round(.steel, 0.006, 1, sides: 12)
            let handle = SCNNode()
            handle.round(.nickel, 0.014, 0.53)
            handle.round(.steel, 0.024, 0.048)
            for sign: Float in [-1, 1] {
                handle.round(.rubber, 0.016, 0.13, at: [0, sign * 0.18, 0])
                handle.round(.steel, 0.023, 0.015, at: [0, sign * 0.255, 0])
            }
            handle.eulerAngles.z = .pi / 2
            root.addChildNode(handle)
            bar = handle
        case .curl, .row, .lateralRaise, .overheadPress, .walkingLunge:
            arms = []
            let weight = Self.dumbbell()
            for grip in grips {
                root.addChildNode(grip)
                grip.addChildNode(weight.clone())
            }
        case .press:
            root.addChildNode(Self.bench())
            arms = grips.enumerated().map { index, grip in
                root.addChildNode(grip)
                return PressArm(root: root, grip: grip, side: index == 0 ? 1 : -1)
            }
        }
    }

    func update() {
        if let bar {
            bar.simdPosition = (grips[0].simdPosition + grips[1].simdPosition) / 2
            cable?.span(bar.simdPosition, Self.outlet)
        }
        for arm in arms {
            arm.update()
        }
    }

    private static func pulley() -> SCNNode {
        let frame = SCNNode()
        frame.block(.steel, [0.09, 2.1, 0.09], [0, 1.05, 0.93])
        frame.block(.steel, [0.085, 0.06, 0.31], [0, 2.085, 0.80])
        frame.block(.rubber, [0.40, 0.06, 0.28], [0, 0.03, 0.93])
        let hub = outlet + Point3(0, 0.018, 0.06)
        frame.round(.steel, 0.067, 0.064, at: hub).eulerAngles.z = .pi / 2
        frame.round(.nickel, 0.042, 0.068, at: hub).eulerAngles.z = .pi / 2
        frame.round(.rubber, 0.018, 0.078, at: hub, sides: 6).eulerAngles.z = .pi / 2
        return frame.flattenedClone()
    }

    private static func support(rack: Bool) -> SCNNode {
        let frame = SCNNode()
        let height: Float = rack ? 0.41 : 0.355
        let center: Float = rack ? -0.19 : -0.57
        let pad: Point3 = rack ? [0.31, 0.074, 1.15] : [0.96, 0.074, 0.30]
        frame.block(.padding, pad, [0, height - 0.037, center], bevel: 0.03)
        frame.block(.steel, [pad.x - 0.05, 0.03, pad.z - 0.05], [0, height - 0.089, center])
        for side: Float in [-1, 1] {
            let x: Float = rack ? 0 : side * 0.34
            let z: Float = rack ? center + side * 0.44 : center
            frame.block(.steel, [0.065, height - 0.10, 0.065], [x, (height - 0.10) / 2, z])
            frame.block(.steel, rack ? [0.44, 0.05, 0.07] : [0.07, 0.05, 0.38], [x, 0.025, z])
            if rack {
                let post = side * 0.49
                frame.block(.steel, [0.06, 1.17, 0.06], [post, 0.585, -0.68])
                frame.block(.steel, [0.09, 0.055, 0.48], [post, 0.028, -0.68])
                frame.block(.nickel, [0.066, 0.045, 0.15], [post, 0.966, -0.62])
                frame.block(.rubber, [0.066, 0.045, 0.025], [post, 1, -0.555])
            }
        }
        return frame.flattenedClone()
    }

    private static func bar(loaded: Bool) -> SCNNode {
        let bar = SCNNode()
        bar.round(.nickel, 0.014, loaded ? 1.8 : 1.14)
        for side: Float in [-1, 1] {
            bar.round(loaded ? .steel : .rubber, 0.015, 0.23, at: [0, side * 0.215, 0])
            if loaded {
                bar.round(.nickel, 0.025, 0.335, at: [0, side * 0.737, 0])
                bar.round(.steel, 0.045, 0.04, at: [0, side * 0.57, 0])
                bar.round(.rubber, 0.205, 0.065, at: [0, side * 0.623, 0], bevel: 0.008)
                bar.round(.steel, 0.163, 0.068, at: [0, side * 0.623, 0])
                bar.round(.rubber, 0.15, 0.07, at: [0, side * 0.623, 0])
                bar.round(.nickel, 0.065, 0.074, at: [0, side * 0.623, 0])
                bar.round(.steel, 0.037, 0.04, at: [0, side * 0.68, 0])
            } else {
                bar.round(.steel, 0.033, 0.058, at: [0, side * 0.55, 0])
                bar.block(.steel, [0.05, 0.05, 0.27], [0, side * 0.55, -0.135])
            }
        }
        return bar.flattenedClone()
    }

    private static func dumbbell() -> SCNNode {
        let weight = SCNNode()
        weight.round(.nickel, 0.015, 0.142)
        for sign: Float in [-1, 1] {
            weight.round(.steel, 0.023, 0.012, at: [0, sign * 0.065, 0])
            weight.round(.rubber, 0.070, 0.043, at: [0, sign * 0.0905, 0], bevel: 0.006)
            weight.round(.steel, 0.055, 0.004, at: [0, sign * 0.111, 0])
            weight.round(.rubber, 0.050, 0.004, at: [0, sign * 0.112, 0])
            weight.round(.nickel, 0.024, 0.006, at: [0, sign * 0.113, 0])
            weight.round(.steel, 0.021, 0.006, at: [0, sign * 0.114, 0])
            weight.round(.rubber, 0.009, 0.003, at: [0, sign * 0.117, 0], sides: 6)
            for y: Float in [0.082, 0.099] {
                weight.round(.steel, 0.0705, 0.002, at: [0, sign * y, 0])
            }
        }
        return weight.flattenedClone()
    }

    private static func bench() -> SCNNode {
        let frame = SCNNode()
        for x: Float in [-0.445, 0.445] {
            frame.block(.steel, [0.073, 0.065, 0.73], [x, 0.049, 0.055])
            for z: Float in [-0.255, 0.365] {
                frame.block(.rubber, [0.092, 0.04, 0.115], [x, 0.02, z])
            }
        }
        frame.block(.steel, [0.90, 0.068, 0.08], [0, 0.052, -0.19])
        frame.block(.steel, [0.90, 0.068, 0.08], [0, 0.052, 0.17])
        frame.block(.steel, [0.085, 1.13, 0.068], [0, 0.60, -0.21])
        frame.block(.steel, [0.10, 0.22, 0.10], [0, 0.19, 0.17])
        frame.block(.nickel, [0.074, 0.12, 0.074], [0, 0.314, 0.17])
        frame.round(.steel, 0.025, 0.055, at: [0, 0.255, 0.234]).eulerAngles.x = .pi / 2
        frame.block(.steel, [0.34, 0.041, 0.36], [0, 0.358, 0.168])
        frame.block(.padding, [0.39, 0.075, 0.419], [0, 0.402, 0.165], bevel: 0.035)
        frame.block(.steel, [0.264, 0.775, 0.04], [0, 0.808, -0.162])
        frame.block(.padding, [0.302, 0.80, 0.068], [0, 0.809, -0.128], bevel: 0.033)
        return frame.flattenedClone()
    }

    private struct PressArm {
        let grip: SCNNode
        let side: Float
        let pivot: Point3
        let sleeve = SCNNode()
        let piston = SCNNode()
        let bracket = SCNNode()

        init(root: SCNNode, grip: SCNNode, side: Float) {
            self.grip = grip
            self.side = side
            pivot = [side * 0.445, 0.118, -0.04]
            let joint = root.round(.steel, 0.075, 0.084, at: pivot)
            joint.eulerAngles.z = .pi / 2
            joint.round(.nickel, 0.038, 0.089)
            joint.round(.rubber, 0.021, 0.095, sides: 6)
            root.addChildNode(sleeve)
            root.addChildNode(piston)
            root.addChildNode(bracket)
            sleeve.round(.steel, 0.039, 0.55, at: [0, 0.275, 0])
            sleeve.round(.nickel, 0.041, 0.023, at: [0, 0.547, 0])
            piston.round(.nickel, 0.026, 1)
            bracket.round(.steel, 0.024, 1)
            grip.round(.rubber, 0.015, 0.174)
            for y: Float in [-0.087, 0.087] {
                grip.round(.nickel, 0.017, 0.009, at: [0, y, 0])
            }
            grip.round(.steel, 0.019, 0.043, at: [0, -0.109, 0])
        }

        func update() {
            let handle = grip.simdPosition + grip.simdOrientation.act([0, -0.11, 0])
            let end = Point3(side * 0.445, handle.y, handle.z)
            let axis = simd_normalize(end - pivot)
            sleeve.simdPosition = pivot
            sleeve.simdOrientation = simd_quatf(from: [0, 1, 0], to: axis)
            piston.span(pivot + axis * 0.54, end)
            bracket.span(handle, end + Point3(side * 0.025, 0, 0))
        }
    }
}

private enum Finish {
    case steel, rubber, nickel, padding

    func material() -> SCNMaterial {
        let shade: (white: CGFloat, gloss: CGFloat, shine: CGFloat) = switch self {
        case .steel: (0.205, 0.65, 0.55)
        case .nickel: (0.39, 0.96, 0.72)
        case .rubber: (0.104, 0.16, 0.21)
        case .padding: (0.135, 0.24, 0.13)
        }
        let material = SCNMaterial()
        material.lightingModel = .blinn
        material.diffuse.contents = UIColor(white: shade.white, alpha: 1)
        material.specular.contents = UIColor(white: shade.gloss, alpha: 1)
        material.shininess = shade.shine
        return material
    }
}

private extension SCNNode {
    @discardableResult
    func round(_ finish: Finish, _ radius: CGFloat, _ height: CGFloat, at center: Point3 = .zero,
               bevel: CGFloat = 0, sides: Int = 36) -> SCNNode
    {
        let geometry = SCNCylinder(radius: radius, height: height - 2 * bevel)
        geometry.radialSegmentCount = sides
        geometry.materials = [finish.material()]
        let part = SCNNode(geometry: geometry)
        if bevel > 0 {
            for sign: CGFloat in [-1, 1] {
                let lip = SCNCone(topRadius: radius - bevel, bottomRadius: radius, height: bevel)
                lip.radialSegmentCount = sides
                lip.materials = geometry.materials
                let node = SCNNode(geometry: lip)
                // Flattened clones can lose the parent transform of nested geometry.
                node.simdPosition = center + Point3(0, Float(sign * (height - bevel) / 2), 0)
                if sign < 0 {
                    node.eulerAngles.x = .pi
                }
                addChildNode(node)
            }
        }
        part.simdPosition = center
        addChildNode(part)
        return part
    }

    func block(_ finish: Finish, _ size: Point3, _ center: Point3, bevel: CGFloat = 0.009) {
        let shape = SCNBox(width: CGFloat(size.x), height: CGFloat(size.y), length: CGFloat(size.z), chamferRadius: bevel)
        shape.materials = [finish.material()]
        let node = SCNNode(geometry: shape)
        node.simdPosition = center
        addChildNode(node)
    }

    func span(_ start: Point3, _ end: Point3) {
        simdPosition = (start + end) / 2
        simdOrientation = simd_quatf(from: [0, 1, 0], to: simd_normalize(end - start))
        simdScale = [1, simd_distance(start, end), 1]
    }
}
