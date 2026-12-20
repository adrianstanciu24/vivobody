//
//  MovementStation.swift
//  vivobody
//
//  Builds fixed station frames once and drives their moving parts from the anatomical contacts.
//

import SceneKit

struct MovementStation {
    typealias Drive = (MovementJoints.Legs, Point3) -> Void
    let update: Drive

    init(_ movement: Demonstration, in root: SCNNode) {
        let frame = SCNNode()
        switch movement {
        case .bandThrust:
            update = Self.band(root)
        case .standingCalf, .singleStandingCalf:
            update = Self.shoulderPads(frame, root, single: movement == .singleStandingCalf)
        default:
            Self.seat(frame, movement)
            switch movement {
            case .hipAbduction, .hipAdduction:
                update = Self.thighLevers(frame, root, inward: movement == .hipAdduction)
            case .legPress, .inclineLegPress, .singleSled, .sledCalf:
                update = Self.sled(frame, root, movement)
            case .seatedCalf, .singleSeatedCalf:
                update = Self.kneePad(frame, root, single: movement == .singleSeatedCalf)
            default:
                update = Self.rollers(frame, root, movement)
            }
        }
        root.addChildNode(frame.flattenedClone())
    }

    private static func seat(_ frame: SCNNode, _ movement: Demonstration) {
        let pitch = movement.stationPitch
        let back = simd_quatf(angle: pitch, axis: [1, 0, 0])
        let center = Point3(0, 0.57, 0) + back.act([0, 0.27, -0.164])
        frame.block(.padding, [0.35, 0.78, 0.074], center, bevel: 0.03).eulerAngles.x = pitch
        frame.block(.padding, [0.44, 0.08, 0.41], [0, 0.407, 0.094], bevel: 0.03)
        frame.block(.steel, [0.38, 0.04, 0.38], [0, 0.35, 0.094])
        frame.block(.steel, [0.095, 0.34, 0.095], [0, 0.17, 0.085])
        let rear = center + back.act([0, 0, -0.055])
        frame.block(.steel, [0.065, rear.y, 0.06], [0, rear.y / 2, rear.z])
        frame.block(.steel, [0.68, 0.06, 0.085], [0, 0.03, rear.z])
        frame.block(.steel, [0.68, 0.06, 0.085], [0, 0.03, 0.19])
        frame.block(.steel, [0.075, 0.06, 0.23 - rear.z], [0, 0.03, (rear.z + 0.19) / 2])
        for sign: Float in [-1, 1] {
            let wrist = movement.stationWrist
            let grip = Point3(sign * (wrist.x - 0.03), wrist.y - 0.078, wrist.z)
            frame.round(.rubber, 0.018, 0.18, at: grip).eulerAngles.x = .pi / 2
            let post = grip - Point3(0, 0, 0.098)
            frame.block(.steel, [0.036, post.y - 0.06, 0.036], [post.x, (post.y + 0.06) / 2, post.z])
            frame.block(.steel, [0.054, 0.06, 0.24 - post.z], [post.x, 0.035, (post.z + 0.19) / 2])
        }
    }

    private static func rollers(_ frame: SCNNode, _ root: SCNNode, _ movement: Demonstration) -> Drive {
        let single = movement == .singleExtension || movement == .singleCurl
        let curl = movement == .legCurl || movement == .singleCurl
        let lever = SCNNode()
        let offset: Float = curl ? -0.098 : 0.098
        if curl {
            frame.round(.padding, 0.055, 0.46, at: [0, 0.701, 0.30]).eulerAngles.z = .pi / 2
            frame.block(.steel, [0.04, 0.37, 0.045], [0.23, 0.52, 0.30])
            if single {
                frame.block(.rubber, [0.42, 0.027, 0.083], [0, 0.69, 0.105])
                for x: Float in [-0.20, 0.20] {
                    frame.block(.rubber, [0.025, 0.26, 0.083], [x, 0.56, 0.105])
                }
            }
        }
        for sign: Float in single ? [1] : [-1, 1] {
            let x = sign * 0.248
            frame.block(.steel, [0.047, 0.535, 0.055], [x, 0.303, 0.46])
            frame.block(.steel, [0.07, 0.06, 0.37], [x, 0.03, 0.35])
            frame.round(.nickel, 0.065, 0.068, at: [x, 0.57, 0.46]).eulerAngles.z = .pi / 2
            lever.block(.steel, [0.042, 0.34, 0.042], [x, -0.16, 0])
            lever.block(.steel, [0.043, 0.043, 0.13], [x, -0.32, offset / 2])
            lever.round(.padding, 0.054, 0.203, at: [sign * 0.112, -0.32, offset]).eulerAngles.z = .pi / 2
        }
        lever.round(.nickel, 0.018, single ? 0.25 : 0.50, at: [single ? 0.125 : 0, -0.32, offset]).eulerAngles.z = .pi / 2
        root.addChildNode(lever)
        return { pose, _ in
            lever.simdPosition = [0, pose.knee.y, pose.knee.z]
            lever.eulerAngles.x = pose.footPitch
        }
    }

    private static func thighLevers(_ frame: SCNNode, _ root: SCNNode, inward: Bool) -> Drive {
        let levers = [SCNNode(), SCNNode()]
        for (index, lever) in levers.enumerated() {
            let sign: Float = index == 0 ? 1 : -1
            let offset: Float = sign * (inward ? -0.085 : 0.096)
            frame.round(.nickel, 0.064, 0.093, at: [sign * 0.109, 0.314, 0])
            lever.block(.steel, [0.055, 0.047, 0.37], [0, 0.274, 0.18])
            lever.block(.steel, [0.124, 0.045, 0.052], [offset / 2, 0.274, 0.36])
            lever.block(.steel, [0.031, 0.31, 0.045], [offset, 0.42, 0.36])
            lever.block(.padding, [0.041, 0.17, 0.18], [offset, 0.568, 0.36], bevel: 0.02)
            lever.block(.steel, [0.04, 0.184, 0.04], [0, 0.192, 0.35])
            lever.block(.steel, [0.04, 0.035, 0.09], [0, 0.10, 0.37])
            lever.block(.rubber, [0.147, 0.03, 0.30], [0, 0.091, 0.528])
            lever.simdPosition.x = sign * 0.109
            root.addChildNode(lever)
        }
        return { pose, _ in
            levers[0].eulerAngles.y = pose.footYaw
            levers[1].eulerAngles.y = -pose.footYaw
        }
    }

    private static func sled(_ frame: SCNNode, _ root: SCNNode, _ movement: Demonstration) -> Drive {
        let split = movement == .singleSled
        let incline = movement == .inclineLegPress || split
        let calf = movement == .sledCalf
        let angle: Float = incline ? -.pi / 4 : 0
        let rotation = simd_quatf(angle: angle, axis: [1, 0, 0])
        let plate = SCNNode()
        plate.eulerAngles.x = angle
        let center: Float = calf ? 0.30 : 0.05
        let offset: Float = split ? 0.196 : 0
        plate.block(.steel, [split ? 0.365 : 0.75, 0.41, 0.052], [offset, center, 0.041])
        plate.block(.rubber, [split ? 0.324 : 0.65, 0.40, 0.015], [offset, center, 0.0075])
        let parked = split ? plate.clone() : nil
        if let parked {
            parked.simdScale.x = -1
            parked.simdPosition = Point3(0, 0.57, 0) + rotation.act([0, 0, 0.92])
            root.addChildNode(parked)
        }
        for side: Float in [-1, 1] {
            let x = side * 0.365
            let origin = Point3(x, 0.57, 0)
            let end = origin + rotation.act([0, 0, 1.19])
            let start = origin + rotation.act([0, 0, 0.32])
            frame.round(.nickel, 0.021, 1).span(start, end)
            frame.block(.steel, [0.06, end.y, 0.06], [x, end.y / 2, end.z])
            frame.block(.steel, [0.065, 0.055, end.z + 0.18], [x, 0.028, end.z / 2])
            frame.block(.steel, [0.05, start.y, 0.05], [x, start.y / 2, start.z])
            let carriage = side < 0 ? parked ?? plate : plate
            carriage.round(.steel, 0.041, 0.15, at: [split ? abs(x) : x, 0, 0.044]).eulerAngles.x = .pi / 2
            if split {
                let stop = origin + rotation.act([0, 0, side < 0 ? 0.88 : 0.63])
                frame.block(.rubber, [0.095, 0.09, 0.046], stop).eulerAngles.x = angle
                carriage.round(.nickel, 0.026, 0.24, at: [0.47, 0, 0.045]).eulerAngles.z = .pi / 2
                carriage.round(.rubber, 0.137, 0.054, at: [0.475, 0, 0.045]).eulerAngles.z = .pi / 2
            }
            if calf {
                plate.block(.steel, [0.038, 0.21, 0.05], [x, 0.08, 0.04])
            }
        }
        root.addChildNode(plate)
        return { pose, _ in
            let foot = simd_quatf(angle: pose.footPitch, axis: [1, 0, 0])
            let contact = pose.ankle + foot.act([0, -0.058, calf ? 0.173 : 0])
            plate.simdPosition = [0, calf ? pose.ankle.y : contact.y, contact.z]
        }
    }

    private static func shoulderPads(_ frame: SCNNode, _ root: SCNNode, single: Bool) -> Drive {
        let load = SCNNode()
        frame.block(.steel, [0.76, 0.065, 0.76], [0, 0.033, -0.05])
        frame.block(.rubber, [single ? 0.20 : 0.46, 0.04, 0.15], [single ? 0.109 : 0, 0.085, 0.153])
        for side: Float in single ? [1] : [-1, 1] {
            let x = side * 0.18
            frame.round(.nickel, 0.024, 1.92, at: [x, 0.96, -0.39])
            load.round(.steel, 0.042, 0.18, at: [x, 0, -0.39])
            load.block(.steel, [0.052, 0.045, 0.40], [x, 0.113, -0.195])
            load.block(.padding, [0.125, 0.075, 0.26], [x, 0.072, -0.10], bevel: 0.025)
        }
        root.addChildNode(load)
        return { _, shoulder in load.simdPosition.y = shoulder.y }
    }

    private static func kneePad(_ frame: SCNNode, _ root: SCNNode, single: Bool) -> Drive {
        let load = SCNNode()
        let x: Float = single ? 0.109 : 0
        let width: Float = single ? 0.184 : 0.41
        frame.block(.steel, [0.61, 0.06, 0.63], [0, 0.03, 0.47])
        frame.block(.rubber, [width, 0.045, 0.14], [x, 0.0825, 0.655])
        frame.round(.nickel, 0.019, 0.92, at: [0.258, 0.46, 0.39])
        load.round(.steel, 0.037, 0.16, at: [0.258, 0.115, 0])
        load.block(.steel, [0.31, 0.04, 0.05], [0.124, 0.157, 0])
        load.block(.padding, [width, 0.083, 0.16], [x, 0.105, 0], bevel: 0.028)
        root.addChildNode(load)
        return { pose, _ in
            load.simdPosition = [0, pose.hip.y + (pose.knee.y - pose.hip.y) * 0.85, 0.39]
        }
    }

    private static func band(_ root: SCNNode) -> Drive {
        let strap = root.block(.rubber, [0.334, 0.022, 0.078], .zero)
        let bands = [root.block(.rubber, [0.012, 1, 0.061], .zero), root.block(.rubber, [0.012, 1, 0.061], .zero)]
        return { pose, _ in
            let buckle = Point3(0, pose.hip.y + 0.112, pose.hip.z)
            strap.simdPosition = buckle
            for (index, band) in bands.enumerated() {
                let side: Float = index == 0 ? 1 : -1
                band.span([0.49 * side, 0.095, -0.08], buckle + Point3(side * 0.165, 0, 0))
            }
        }
    }
}
