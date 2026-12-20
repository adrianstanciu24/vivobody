//
//  MovementAttachments.swift
//  vivobody
//
//  Connects anatomical grips and foot contacts to fixed supports and moving levers.
//

import SceneKit

struct MovementAttachments {
    typealias Drive = (MovementJoints.Legs, MovementJoints.Arm) -> Void
    let update: Drive

    init(_ movement: Demonstration, root: SCNNode, grips: [SCNNode]) {
        let fixed = SCNNode()
        let handles = movement.singleArmRow ? [grips[0]] : grips
        if !movement.footStraps, movement != .invertedRow, movement != .latPulldown {
            for handle in handles {
                root.addChildNode(handle)
                handle.round(.rubber, 0.016, 0.158)
                for sign: Float in [-1, 1] {
                    handle.round(.nickel, 0.019, 0.014, at: [0, 0.082 * sign, 0])
                }
            }
        }
        switch movement {
        case .invertedRow, .latPulldown:
            update = Self.bar(movement, root, fixed, grips)
        case .bandReverse:
            let band = root.block(.padding, [0.014, 1, 0.042], .zero)
            update = { _, _ in band.span(grips[0].simdPosition, grips[1].simdPosition) }
        case .bandFly, .cableReverse, .cablePress, .singleCableRow, .singleCableWide:
            update = Self.cables(movement, root, fixed, handles)
        case .machinePreacher, .machineTriceps:
            update = Self.armPad(movement, root, fixed, grips)
        case .machineReverse, .machineFly:
            update = Self.fly(movement, root, fixed, grips)
        case .machineDip, .machineRow, .machineWideRow, .singleMachineRow, .singleMachineWide, .machinePulldown:
            update = Self.levers(movement, root, fixed, handles)
        default:
            update = Self.straps(movement, root, fixed, grips)
        }
        if movement == .machineReverse || movement == .machineRow || movement == .machineWideRow
            || movement == .singleMachineRow || movement == .singleMachineWide
        {
            fixed.block(.padding, [0.22, 0.32, 0.076], [0, 0.893, 0.129], bevel: 0.029)
            fixed.block(.steel, [0.054, 0.90, 0.049], [0, 0.45, 0.19])
        }
        if movement == .latPulldown || movement == .machinePulldown {
            fixed.round(.padding, 0.064, 0.55, at: [0, 0.67, 0.28]).eulerAngles.z = .pi / 2
            fixed.block(.steel, [0.044, 0.64, 0.044], [0, 0.33, 0.28])
            fixed.block(.steel, [0.08, 0.05, 0.82], [0, 0.025, 0.24])
        }
        root.addChildNode(fixed.flattenedClone())
    }

    private static func straps(_ movement: Demonstration, _ root: SCNNode, _ fixed: SCNNode, _ grips: [SCNNode]) -> Drive {
        let anchor = movement.suspensionAnchor
        fixed.round(.steel, 0.028, CGFloat(2 * anchor.x + 0.16), at: [0, anchor.y, anchor.z]).eulerAngles.z = .pi / 2
        let contact = movement.footStraps
        let heel = movement == .trxHamstring
        let branches: [Drive] = grips.enumerated().map { index, grip in
            let sign: Float = index == 0 ? 1 : -1
            let mirror = Point3(sign, 1, 1)
            let top = anchor * mirror
            fixed.round(.nickel, 0.036, 0.049, at: top).eulerAngles.z = .pi / 2
            let strap = root.block(.padding, [0.034, 1, 0.012], .zero)
            let buckle = root.block(.nickel, [0.049, 0.043, 0.019], .zero)
            let sides = [-1, 1].map { _ in root.block(.rubber, [0.024, 1, 0.012], .zero) }
            if contact {
                root.addChildNode(grip)
                grip.block(.padding, [0.154, 0.022, 0.105], [0, -0.011, 0])
                for x: Float in [-0.07, 0.07] {
                    grip.block(.rubber, [0.018, 0.077, 0.1], [x, 0.032, 0])
                }
            }
            return { pose, _ in
                if contact, movement != .trxClimber {
                    let pitch = simd_quatf(angle: pose.footPitch, axis: [1, 0, 0])
                    let offset: Point3 = heel ? [0, -0.058, 0] : pitch.act([0, -0.058, 0.20])
                    grip.simdPosition = (pose.ankle + offset) * mirror
                }
                let center = grip.simdPosition
                let split = center + simd_normalize(top - center) * (contact ? 0.29 : 0.16)
                strap.span(split, top)
                buckle.simdPosition = split + (top - split) * 0.12
                buckle.simdOrientation = strap.simdOrientation
                for (i, side) in sides.enumerated() {
                    let direction: Float = i == 0 ? 1 : -1
                    let offset: Point3 = contact ? [direction * 0.07, 0.054, 0] : grip.simdOrientation.act([0, direction * 0.082, 0])
                    side.span(center + offset, split)
                }
            }
        }
        return { pose, arm in
            for branch in branches {
                branch(pose, arm)
            }
        }
    }

    private static func tower(_ fixed: SCNNode, outlet: Point3, rear: Bool) {
        let sign: Float = rear ? -1 : 1
        let height = max(1.27, outlet.y + 0.16)
        let base = Point3(outlet.x, 0, outlet.z + sign * 0.12)
        fixed.block(.steel, [0.078, height, 0.078], base + Point3(0, height / 2, 0))
        fixed.block(.rubber, [0.24, 0.052, 0.32], base + Point3(0, 0.026, 0))
        fixed.block(.steel, [0.042, 0.045, 0.16], outlet + Point3(0, 0.057, sign * 0.06))
        fixed.round(.rubber, 0.057, 0.04, at: outlet).eulerAngles.z = .pi / 2
        fixed.round(.nickel, 0.022, 0.049, at: outlet).eulerAngles.z = .pi / 2
    }

    private static func cables(_ movement: Demonstration, _ root: SCNNode, _ fixed: SCNNode, _ handles: [SCNNode]) -> Drive {
        let band = movement == .bandFly
        let branches: [Drive] = handles.enumerated().map { index, handle in
            let sign: Float = index == 0 ? 1 : -1
            let outlet: Point3 = switch movement {
            case .bandFly: [sign * 0.925, 1.43, -0.47]
            case .cablePress: [sign * 0.68, 1.29, -0.60]
            case .cableReverse: [-sign * 0.86, 1.65, 0.95]
            case .singleCableWide: [0.38, 1.05, 0.76]
            default: [0.18, 0.35, 0.76]
            }
            if band {
                fixed.round(.steel, 0.026, 1.52, at: [outlet.x, 0.76, outlet.z])
                fixed.block(.steel, [0.19, 0.045, 0.25], [outlet.x, 0.023, outlet.z])
                fixed.round(.nickel, 0.04, 0.066, at: outlet)
            } else {
                tower(fixed, outlet: outlet, rear: movement == .cablePress)
            }
            let line = band ? root.block(.padding, [0.012, 1, 0.038], .zero) : root.round(.nickel, 0.0045, 1, sides: 8)
            let sides = [-1, 1].map { _ in root.round(.steel, 0.009, 1, sides: 10) }
            return { _, _ in
                let center = handle.simdPosition
                let joint = center + simd_normalize(outlet - center) * 0.112
                line.span(joint, outlet)
                for (i, edge) in sides.enumerated() {
                    edge.span(center + handle.simdOrientation.act([0, i == 0 ? 0.082 : -0.082, 0]), joint)
                }
            }
        }
        return { pose, arm in
            for branch in branches {
                branch(pose, arm)
            }
        }
    }

    private static func bar(_ movement: Demonstration, _ root: SCNNode, _ fixed: SCNNode, _ grips: [SCNNode]) -> Drive {
        let suspended = movement == .latPulldown
        let shaft = root.round(.nickel, 0.014, 1.02)
        shaft.eulerAngles.z = .pi / 2
        for side: Float in [-1, 1] {
            shaft.round(.rubber, 0.017, 0.17, at: [0, side * (suspended ? 0.35 : 0.18), 0])
        }
        if suspended {
            let top = Point3(0, 1.93, 0.21)
            fixed.block(.steel, [0.074, 1.98, 0.074], [0, 0.99, -0.33])
            fixed.block(.steel, [0.076, 0.058, 0.61], [0, 1.97, -0.06])
            fixed.block(.steel, [0.072, 0.06, 0.46], [0, 0.03, -0.19])
            fixed.round(.rubber, 0.053, 0.048, at: top).eulerAngles.z = .pi / 2
            fixed.round(.nickel, 0.021, 0.054, at: top).eulerAngles.z = .pi / 2
            let cable = root.round(.nickel, 0.005, 1)
            return { _, _ in
                shaft.simdPosition = (grips[0].simdPosition + grips[1].simdPosition) / 2
                cable.span(shaft.simdPosition, top)
            }
        }
        let posts = [-1, 1].map { _ in root.block(.steel, [0.05, 1, 0.05], .zero) }
        return { _, _ in
            shaft.simdPosition = (grips[0].simdPosition + grips[1].simdPosition) / 2
            for (index, post) in posts.enumerated() {
                let base = Point3(index == 0 ? 0.47 : -0.47, 0, shaft.simdPosition.z)
                post.span(base, base + Point3(0, shaft.simdPosition.y, 0))
            }
        }
    }

    private static func armPad(_ movement: Demonstration, _ root: SCNNode, _ fixed: SCNNode, _ grips: [SCNNode]) -> Drive {
        let curl = movement == .machinePreacher
        let pivot = Point3(0, curl ? 0.866 : 0.918, curl ? 0.143 : 0.336)
        let tilt: Float = .pi / 2 - (curl ? 0.84 : 1.09)
        let pad = pivot + simd_quatf(angle: tilt, axis: [1, 0, 0]).act([0, -0.082, -0.135])
        fixed.block(.padding, [0.54, 0.073, 0.315], pad, bevel: 0.028).eulerAngles.x = tilt
        fixed.round(.steel, 0.025, 0.70, at: pivot).eulerAngles.z = .pi / 2
        if !curl {
            fixed.block(.padding, [0.31, 0.27, 0.074], [0, 0.581, -0.15], bevel: 0.026)
            fixed.block(.steel, [0.05, 0.56, 0.05], [0, 0.28, -0.19])
            fixed.round(.rubber, 0.036, 0.68, at: [0, 0.134, 0.592]).eulerAngles.z = .pi / 2
            for side: Float in [-0.32, 0.32] {
                fixed.block(.steel, [0.041, 0.128, 0.045], [side, 0.066, 0.592])
            }
        }
        fixed.block(.steel, [0.64, 0.05, 0.055], [0, 0.03, 0])
        let levers = grips.enumerated().map { index, _ in
            let sign: Float = index == 0 ? 1 : -1
            let x = sign * 0.32
            fixed.block(.steel, [0.055, pivot.y, 0.058], [x, pivot.y / 2, pivot.z])
            fixed.block(.steel, [0.068, 0.06, 0.79], [x, 0.03, 0.25])
            fixed.round(.nickel, 0.055, 0.064, at: pivot + Point3(x, 0, 0)).eulerAngles.z = .pi / 2
            return (root.block(.steel, [0.037, 1, 0.041], .zero), root.round(.nickel, 0.014, 1))
        }
        return { _, arm in
            for (i, pair) in levers.enumerated() {
                let handle = grips[i]
                let direction = handle.simdOrientation.act(Point3(0, 1, 0))
                let sign: Float = i == 0 ? 1 : -1
                let end = handle.simdPosition + direction * (curl ? (direction.x * sign > 0 ? 0.082 : -0.082) : -0.082)
                let outer = Point3(sign * 0.32, end.y, end.z)
                pair.0.span([outer.x, arm.elbow.y, arm.elbow.z], outer)
                pair.1.span(outer, end)
            }
        }
    }

    private static func fly(_ movement: Demonstration, _ root: SCNNode, _ fixed: SCNNode, _ grips: [SCNNode]) -> Drive {
        let z: Float = movement == .machineFly ? -0.22 : 0.20
        fixed.block(.steel, [0.068, 1.53, 0.068], [0, 0.765, z])
        fixed.block(.steel, [0.07, 0.06, 0.34], [0, 1.52, -0.025])
        fixed.block(.steel, [0.47, 0.055, 0.064], [0, 1.52, -0.062])
        let links = grips.enumerated().map { index, _ in
            let x: Float = index == 0 ? 0.179 : -0.179
            fixed.round(.nickel, 0.052, 0.11, at: [x, 1.49, -0.062])
            return (root.block(.steel, [0.04, 1, 0.045], .zero), root.round(.steel, 0.018, 1))
        }
        return { _, arm in
            for (i, pair) in links.enumerated() {
                let grip = grips[i].simdPosition
                let corner = Point3(grip.x, 1.45, grip.z)
                pair.0.span([i == 0 ? arm.shoulder.x : -arm.shoulder.x, 1.45, arm.shoulder.z], corner)
                pair.1.span(corner, grip + Point3(0, 0.079, 0))
            }
        }
    }

    private static func levers(_ movement: Demonstration, _ root: SCNNode, _ fixed: SCNNode, _ handles: [SCNNode]) -> Drive {
        let overhead = movement == .machinePulldown
        let dip = movement == .machineDip
        let x: Float = movement.wideStationRow ? 0.575 : 0.435
        let y: Float = overhead ? 1.82 : 0.13
        let z: Float = overhead ? 0.53 : dip ? -0.09 : 0.69
        fixed.block(.steel, [2 * x + 0.08, 0.065, 0.066], [0, y, z])
        fixed.block(.steel, [2 * x + 0.08, 0.06, 0.08], [0, 0.03, z])
        if !dip {
            fixed.block(.steel, [0.068, 0.052, z], [0, 0.032, z / 2])
        }
        let links = handles.enumerated().map { index, _ in
            let side: Float = index == 0 ? 1 : -1
            let pivot = Point3(x * side, y, z)
            fixed.block(.steel, [0.057, y, 0.061], [pivot.x, y / 2, z])
            fixed.round(.nickel, 0.063, 0.07, at: pivot).eulerAngles.z = .pi / 2
            return (pivot, root.round(.steel, 0.032, 1), root.round(.nickel, 0.019, 1), root.round(.steel, 0.018, 1))
        }
        return { _, _ in
            for (i, link) in links.enumerated() {
                let handle = handles[i]
                let axis = handle.simdOrientation.act(Point3(0, 1, 0))
                let offset: Float = movement == .machineWideRow ? (axis.x * link.0.x > 0 ? 0.082 : -0.082)
                    : overhead || dip ? (axis.z > 0 ? 0.082 : -0.082) : -0.082
                let end = handle.simdPosition + axis * offset
                let joint = Point3(link.0.x, end.y, end.z)
                let sleeve = link.0 + simd_normalize(joint - link.0) * (overhead ? 0.27 : 0.38)
                link.1.span(link.0, sleeve)
                link.2.span(sleeve, joint)
                link.3.span(joint, end)
            }
        }
    }
}
