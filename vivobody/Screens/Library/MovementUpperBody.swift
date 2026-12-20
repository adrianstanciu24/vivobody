//
//  MovementUpperBody.swift
//  vivobody
//
//  Solves supported arm paths and independent working-side grips.
//

import simd

extension Demonstration {
    var singleArmRow: Bool {
        self == .singleMachineRow || self == .singleMachineWide || self == .singleCableRow || self == .singleCableWide
    }

    var wideStationRow: Bool {
        self == .machineWideRow || self == .singleMachineWide || self == .singleCableWide
    }
}

extension MovementJoints {
    func restingArm(_ stance: Legs) -> Arm {
        let origin = stance.torsoPoint(shoulder - hip)
        let target = stance.hip + Point3(0.10, 0.135, 0.24)
        return anchoredArm(origin, target, pole: [0.5, 0, -1], palm: [0, -1, 0])
    }

    func flyArm(_ movement: Demonstration, _ progress: Float, origin: Point3, side: Float = 1) -> Arm {
        let closing = movement == .bandFly || movement == .machineFly
        let crossed = movement == .cableReverse
        let spread = closing ? 1 - progress : progress
        let start: Float = crossed ? -0.34 : closing ? -0.084 : -0.012
        let angle = start + (.pi / 2 - start) * spread
        let bend: Float = 0.26
        // Stagger the crossed grips vertically, not the elbows or the torso.
        let tilt: Float = crossed ? side * 0.132 * (1 - spread) : 0
        let sweep = simd_quatf(angle: -tilt, axis: [1, 0, 0])
        let upper = sweep.act(Point3(sin(angle), 0, cos(angle)))
        let lower = sweep.act(Point3(sin(angle - bend), 0, cos(angle - bend)))
        let joint = origin + upper * simd_distance(shoulder, elbow)
        let palm: Point3 = crossed ? sweep.act([0, -1, 0]) : [-lower.z, 0, lower.x]
        return Arm(shoulder: origin, elbow: joint, wrist: joint + lower * simd_distance(elbow, wrist), palm: palm)
    }

    func stationArm(_ movement: Demonstration, _ progress: Float, origin: Point3) -> Arm {
        switch movement {
        case .machinePreacher, .machineTriceps:
            let curl = movement == .machinePreacher
            let angle: Float = curl ? 0.84 : 1.09
            let end = angle + (curl ? 2.04 * progress : 1.95 * (1 - progress))
            let joint = origin + Point3(0, -cos(angle), sin(angle)) * simd_distance(shoulder, elbow)
            let hand = joint + Point3(0, -cos(end), sin(end)) * simd_distance(elbow, wrist)
            return Arm(shoulder: origin, elbow: joint, wrist: hand, palm: curl ? [0, sin(end), cos(end)] : [-1, 0, 0])
        case .latPulldown, .machinePulldown:
            let cable = movement == .latPulldown
            let dx: Float = cable ? 0.172 : 0.118
            let front: Float = cable ? 0.216 : 0.158
            let top = sqrt(armLength * armLength - dx * dx - front * front)
            let end: Float = cable ? -0.117 : -0.146
            let z = front + 0.049 * sin(.pi * progress)
            let target = origin + Point3(dx, top + (end - top) * progress, z)
            return anchoredArm(origin, target, pole: [0.42, -1, -0.24], palm: cable ? [0, 0, 1] : [-1, 0, 0])
        case .machineDip:
            let start = Point3(0.16, 0.012, 0.315)
            let end = simd_normalize(Point3(0.22, -1, 0.25)) * armLength
            let target = origin + simd_mix(start, end, Point3(repeating: progress))
            return anchoredArm(origin, target, pole: [0.73, 0, -1], palm: [-1, 0, 0])
        case .cablePress:
            let start = Point3(0.17, -0.114, 0.155)
            let finish = simd_normalize(Point3(-0.12, -0.12, 1)) * armLength
            let shoulder = origin + Point3(0, 0, 0.036 * progress)
            let reach = simd_mix(start, finish, Point3(repeating: progress))
            return anchoredArm(shoulder, shoulder + reach, pole: [0.76, -0.57, 0], palm: [-1, 0, 0])
        default:
            let wide = movement.wideStationRow
            let cable = movement == .singleCableRow || movement == .singleCableWide
            let shoulder = origin + Point3(0, 0, 0.036 - 0.059 * progress)
            let dx: Float = wide ? 0.258 : 0.06
            let dy: Float = wide ? 0 : cable ? -0.244 : -0.18
            let reach = sqrt(armLength * armLength - dx * dx - dy * dy)
            let z = reach + ((wide ? 0.235 : 0.167) - reach) * progress
            let target = shoulder + Point3(dx, dy, z)
            let pole: Point3 = wide ? [1, 0, -1] : [0.24, -0.46, -1]
            return anchoredArm(shoulder, target, pole: pole, palm: movement == .machineWideRow ? [0, -1, 0] : [-1, 0, 0])
        }
    }
}
