//
//  MovementSuspension.swift
//  vivobody
//
//  Constrains suspended bodies to planted contacts and fixed-length straps.
//

import simd

extension Demonstration {
    var footStraps: Bool {
        switch self {
        case .trxPushUp, .trxTuck, .trxPike, .trxPlank, .trxHamstring, .trxClimber: true
        default: false
        }
    }

    var trunkGrip: Bool {
        self == .trxHighRow || self == .trxLowRow || self == .trxPress
    }

    var suspensionAnchor: Point3 {
        switch self {
        case .trxHamstring: [0.11, 2.12, 0.83]
        case .trxPlank, .trxPushUp, .trxPike, .trxTuck, .trxClimber: [0.11, 2.12, -0.94]
        case .trxSquat, .trxSingleSquat: [0.12, 2.03, 1.03]
        case .trxRollout: [0.25, 2.19, -0.62]
        case .trxPress: [0.57, 2.19, -0.98]
        case .trxExtension: [0.32, 2.19, -0.93]
        default: [0.095, 2.22, 1.06]
        }
    }
}

extension MovementJoints {
    private var legLength: Float {
        simd_distance(hip, knee) + simd_distance(knee, ankle)
    }

    private var uprightShoulder: Point3 {
        [shoulder.x, legLength + shoulder.y - hip.y, shoulder.z - hip.z]
    }

    private func localArm(_ movement: Demonstration, _ t: Float) -> Arm {
        let origin = uprightShoulder
        if movement.trunkGrip {
            let press = movement == .trxPress
            let high = movement == .trxHighRow
            let start: Point3 = press ? [0.075, 0.12, 0.50] : high ? [0.045, -0.13, 0.50] : [0.035, -0.22, 0.47]
            let finish: Point3 = press ? [0.18, -0.09, 0.094] : high ? [0.27, 0, 0.245] : [0.042, -0.17, 0.135]
            let reach = simd_mix(simd_normalize(start) * armLength, finish, Point3(repeating: t))
            let pole: Point3 = press ? [0.65, -0.45, -1] : high ? [1, 0, -1] : [0.22, -0.55, -1]
            return anchoredArm(origin, origin + reach, pole: pole, palm: press ? [0, -1, 0] : [-1, 0, 0])
        }
        let rollout = movement == .trxRollout
        let angle: Float = rollout ? -0.78 + 2.23 * t : movement == .trxCurl ? 0.21 : 0.26
        let flexion: Float = rollout ? 0.055 : 2.42 * t
        let end = angle + flexion
        let joint = origin + Point3(0, sin(angle), cos(angle)) * simd_distance(shoulder, elbow)
        let hand = joint + Point3(0, sin(end), cos(end)) * simd_distance(elbow, wrist)
        let palm = Point3(0, cos(end), -sin(end)) * (movement == .trxCurl ? 1 : -1)
        return Arm(shoulder: origin, elbow: joint, wrist: hand, palm: palm)
    }

    private func gripVector(_ movement: Demonstration, _ t: Float) -> Point3 {
        let pose = localArm(movement, t)
        let fingers: Point3 = movement.trunkGrip ? [0, 0, 1] : simd_normalize(pose.wrist - pose.elbow)
        return pose.wrist + fingers * 0.078 + pose.palm * 0.030
    }

    private var rowWrist: Point3 {
        let finish = simd_quatf(angle: -1.075, axis: [1, 0, 0])
        return Point3(0, 0.084, 0.66) + finish.act(uprightShoulder) + Point3(0, 0.091, 0.106)
    }

    func inclinedBody(_ movement: Demonstration, _ progress: Float) -> Legs {
        let inverted = movement == .invertedRow
        let facing = inverted || movement == .trxCurl || movement == .trxHighRow || movement == .trxLowRow
        let foot = Point3(hip.x, facing ? 0.084 : 0.068, inverted ? 0.66 : facing ? 0.35 : -0.44)
        let base = Point3(0, foot.y, foot.z)
        let anchor = (inverted ? rowWrist : movement.suspensionAnchor) - base
        let start: Float = facing ? -0.81 : movement == .trxRollout ? 0.18 : 0.30
        let rest = simd_quatf(angle: start, axis: [1, 0, 0])
        let length = inverted ? armLength : simd_distance(rest.act(gripVector(movement, 0)), anchor)
        let point = inverted ? uprightShoulder : gripVector(movement, progress)
        // The hand follows an arc about the ankle. Intersect it with the strap
        // sphere after removing the lateral offset between hand and anchor.
        let a = hypot(anchor.y, anchor.z)
        let b = hypot(point.y, point.z)
        let cosine = (a * a + b * b + pow(point.x - anchor.x, 2) - length * length) / (2 * a * b)
        let delta = acos(simd_clamp(cosine, -1, 1))
        let angle = atan2(anchor.z, anchor.y) - atan2(point.z, point.y) + (facing ? -delta : delta)
        let pitch = inverted ? angle + (-1.075 - angle) * progress : angle
        let rotation = simd_quatf(angle: pitch, axis: [1, 0, 0])
        let up = rotation.act(Point3(0, 1, 0))
        return Legs(hip: foot + up * legLength, knee: foot + up * simd_distance(ankle, knee),
                    ankle: foot, trunk: rotation, footPitch: facing ? (inverted ? -1.04 : -0.45) : 0)
    }

    func suspensionArm(_ movement: Demonstration, _ progress: Float, legs: Legs) -> Arm {
        let origin = legs.torsoPoint(shoulder - hip)
        if movement == .invertedRow {
            return anchoredArm(origin, rowWrist, pole: [0.72, -1, -0.64], palm: [0, 0, -1])
        }
        if movement == .trxSquat {
            let anchor = movement.suspensionAnchor
            let angle = 0.81 + 0.043 * progress
            let grip = anchor - Point3(-0.075, sin(angle), cos(angle)) * 1.13
            let target = grip + Point3(0.03, 0, -0.078)
            return anchoredArm(origin, target, pole: [0.25, -1, 0], palm: [-1, 0, 0])
        }
        let pose = localArm(movement, progress)
        return Arm(shoulder: origin, elbow: origin + legs.trunk.act(pose.elbow - pose.shoulder),
                   wrist: origin + legs.trunk.act(pose.wrist - pose.shoulder), palm: legs.trunk.act(pose.palm))
    }

    func suspendedLegs(_ movement: Demonstration, _ progress: Float, start: Legs) -> Legs {
        let pike = movement == .trxPike
        let angle = (pike ? 0.45 : 0.415) * progress
        let offset = simd_quatf(angle: start.footPitch, axis: [1, 0, 0]).act(Point3(0, -0.058, 0.20))
        let foot = cradleArc(movement, ankle: start.ankle, offset: offset, angle: angle)
        let fixed = start.torsoPoint(shoulder - hip)
        let chest = Point3(hip.x, fixed.y, fixed.z)
        let spine = shoulder - hip
        let trunkLength = hypot(spine.y, spine.z)
        let pelvis: Point3
        let pitch: Float
        if pike {
            pelvis = bend(foot, chest, lengths: (legLength, trunkLength), pole: [0, 1, 0])
            let line = chest - pelvis
            pitch = atan2(line.z, line.y) - atan2(spine.z, spine.y)
        } else {
            let initial = chest - start.hip
            pitch = atan2(initial.z, initial.y) - atan2(spine.z, spine.y) + 0.75 * progress
            pelvis = chest - simd_quatf(angle: pitch, axis: [1, 0, 0]).act([0, spine.y, spine.z])
        }
        let joint = pike ? foot + simd_normalize(pelvis - foot) * simd_distance(ankle, knee)
            : bend(pelvis, foot, lengths: (simd_distance(hip, knee), simd_distance(knee, ankle)), pole: [0, -1, 0])
        return Legs(hip: pelvis, knee: joint, ankle: foot, trunk: simd_quatf(angle: pitch, axis: [1, 0, 0]), footPitch: start.footPitch)
    }

    func suspendedCurl(_ progress: Float) -> Legs {
        let pelvis = Point3(hip.x, 0.262, -0.045)
        let angle = progress * 0.249
        let foot = cradleArc(.trxHamstring, ankle: pelvis + Point3(0, 0, legLength), offset: [0, -0.058, 0], angle: -angle)
        let joint = bend(pelvis, foot, lengths: (simd_distance(hip, knee), simd_distance(knee, ankle)), pole: [0, 1, 0])
        return Legs(hip: pelvis, knee: joint, ankle: foot,
                    trunk: simd_quatf(angle: -.pi / 2 - 0.205, axis: [1, 0, 0]), footPitch: -.pi / 2)
    }

    private func cradleArc(_ movement: Demonstration, ankle: Point3, offset: Point3, angle: Float) -> Point3 {
        let pivot = movement.suspensionAnchor - offset
        return pivot + simd_quatf(angle: -angle, axis: [1, 0, 0]).act(ankle - pivot)
    }
}
