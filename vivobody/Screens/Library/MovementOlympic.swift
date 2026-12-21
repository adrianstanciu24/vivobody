//
//  MovementOlympic.swift
//  vivobody
//
//  The bar and both legs share one lift timeline so the catch and foot recovery stay synchronized.
//

import SceneKit

struct MovementOlympic: MovementRecipe {
    let movement: Demonstration

    private var snatch: Bool {
        switch movement {
        case .hangSnatch, .hangSquatSnatch, .powerSnatch, .squatSnatch, .snatchPull, .snatchHighPull, .overheadSquat, .snatchBalance: true
        default: false
        }
    }

    private var grip: Float {
        snatch ? 0.463 : 0.245
    }

    var camera: (target: Point3, height: Float, width: Float, elevation: Float, angle: Double) {
        let overhead = switch movement {
        case .pushJerk, .splitJerk, .cleanJerk, .powerCleanJerk, .thruster, .barPushPress, .bellPushPress: true
        case .snatchPull, .snatchHighPull: false
        default: snatch
        }
        return ([0, overhead ? 1.08 : 0.93, 0.03], overhead ? 1.26 : 1.12, movement == .bellPushPress ? 0.73 : 1.04, 0.09, snatch ? 0.61 : 0.87)
    }

    private struct Lift {
        var pull: Float = 1
        var squat: Float = 0
        var rack: Float = 0
        var overhead: Float = 0
        var shrug: Float = 0
        var flight: Float = 0
        var split: Float = 0
        var highPull: Float = 0
        var frontRecovery: Float = 0
        var rearRecovery: Float = 0

        mutating func jerk(_ j: MovementJoints, _ t: Float) {
            squat += 0.31 * (j.smooth(t, 0.454, 0.511) - j.smooth(t, 0.511, 0.552))
            flight = 0.047 * sin(.pi * j.smooth(t, 0.541, 0.604))
            split = j.smooth(t, 0.544, 0.604)
            frontRecovery = j.smooth(t, 0.655, 0.711)
            rearRecovery = j.smooth(t, 0.71, 0.765)
            overhead = j.smooth(t, 0.531, 0.602) - j.smooth(t, 0.793, 0.854)
        }
    }

    private func lift(_ j: MovementJoints, _ t: Float) -> Lift {
        func ease(_ start: Float, _ end: Float) -> Float {
            j.smooth(t, start, end)
        }
        var pose = Lift()
        switch movement {
        case .splitJerk:
            pose.rack = 1
            pose.jerk(j, 0.43 + 0.45 * t)
        case .overheadSquat:
            pose.rack = 1
            pose.overhead = 1
            pose.squat = ease(0.03, 0.43) - ease(0.55, 0.95)
        case .snatchBalance:
            pose.rack = 1
            pose.squat = 0.29 * (ease(0.02, 0.17) - ease(0.17, 0.26))
            pose.flight = 0.034 * sin(.pi * ease(0.24, 0.33))
            pose.squat += ease(0.265, 0.395) - ease(0.47, 0.72)
            pose.overhead = ease(0.24, 0.38) - ease(0.78, 0.926)
            pose.squat += 0.23 * (ease(0.89, 0.94) - ease(0.94, 1))
        case .floorCleanPull, .snatchPull, .cleanHighPull, .snatchHighPull:
            pose.pull = 0.57 * ease(0.035, 0.32) + 0.43 * ease(0.29, 0.42) - ease(0.65, 0.98)
            pose.shrug = ease(0.375, 0.435) - ease(0.51, 0.62)
            if movement == .cleanHighPull || movement == .snatchHighPull {
                pose.highPull = ease(0.42, 0.50) - ease(0.54, 0.65)
            }
        case .barPushPress, .bellPushPress, .pushJerk, .thruster:
            let jerk = movement == .pushJerk
            let deep = movement == .thruster
            let depth: Float = deep ? 1 : 0.32
            pose.squat = depth * (ease(0.015, deep ? 0.29 : 0.19) - ease(deep ? 0.29 : 0.19, deep ? 0.47 : 0.31))
            if jerk {
                pose.flight = 0.067 * sin(.pi * ease(0.29, 0.407))
                pose.squat += 0.46 * (ease(0.34, 0.455) - ease(0.49, 0.66))
            }
            pose.rack = 1
            pose.overhead = ease(deep ? 0.405 : 0.26, jerk ? 0.397 : deep ? 0.55 : 0.435) - ease(0.70, 0.97)
        case .cleanPull:
            pose.pull = 1 - 0.62 * (ease(0.03, 0.20) - ease(0.366, 0.46))
            pose.shrug = ease(0.422, 0.486) - ease(0.58, 0.76)
        default:
            let combined = movement == .cleanJerk || movement == .powerCleanJerk
            let fullHang = movement == .hangSquatClean || movement == .hangSquatSnatch
            let hang = fullHang || movement == .hangClean || movement == .hangSnatch
            let deep = fullHang || movement == .cleanJerk || movement == .squatClean || movement == .squatSnatch
            let drive: Float = combined ? 0.17 : movement == .hangClean ? 0.426 : 0.30
            let catchTime = drive + (combined ? 0.064 : 0.115)
            let stand: Float = combined ? 0.393 : 0.68
            let lower: Float = combined ? 0.81 : 0.72
            let finish: Float = combined ? 0.895 : 0.833
            let reset = ease(finish, 0.986)
            if hang {
                let start: Float = movement == .hangSnatch ? 0.37 : 1
                let load = ease(0, movement == .hangClean ? 0.17 : 0.205)
                let extend = ease(movement == .hangClean ? 0.345 : 0.205, drive)
                pose.pull = start + (0.22 - start) * load + 0.78 * extend - (1 - start) * reset
            } else {
                let first = ease(0.035, drive * 0.77)
                let second = ease(drive * 0.69, drive)
                pose.pull = 0.57 * first + 0.43 * second - reset
            }
            pose.shrug = ease(drive - 0.034, drive + 0.009) - ease(drive + 0.012, catchTime)
            pose.rack = ease(drive + 0.006, catchTime - 0.013) - ease(lower, finish)
            pose.squat = (deep ? 1 : 0.435) * (ease(drive + 0.016, catchTime) - ease(catchTime + 0.024, stand))
            if snatch {
                pose.overhead = pose.rack
            }
            if combined {
                pose.jerk(j, t)
                pose.rack = ease(drive + 0.006, catchTime - 0.013) - ease(0.856, finish)
            }
        }
        return pose
    }

    func legs(_ j: MovementJoints, _ t: Float, other: Bool) -> MovementJoints.Legs {
        let pose = lift(j, t)
        let pull = j.pullStance(.deadlift, pose.pull, gripWidth: grip)
        let width: Float = 0.135
        let dip = j.stance(width: width, shin: 38, thigh: -100, depth: pose.squat, lean: 0.37, upright: 2)
        var base = pose.pull < 1 && pose.squat == 0 ? pull : dip
        if pose.pull < 1, movement != .cleanPull, t < 0.45 {
            let rebend = j.smooth(pose.pull, 0.37, 0.66) - j.smooth(pose.pull, 0.66, 1)
            let hip = pull.hip + Point3(0, -0.029, 0.057) * rebend
            base = j.supportedLeg(hip, foot: pull.ankle, pitch: pull.trunk.angle)
        }
        let rise = pose.shrug * 0.038
        let heel = rise / 0.21
        let shift = Point3(0, pose.flight + rise, 0)
        if pose.split > pose.rearRecovery {
            let recover = other ? pose.rearRecovery : pose.frontRecovery
            let travel = pose.split - recover
            let pitch: Float = other ? 0.93 * travel : 0
            let step = Point3(0, 0.048 * sin(.pi * recover) + 0.21 * sin(pitch), (other ? -0.425 : 0.36) * travel)
            let depth = pose.split - 0.5 * (pose.frontRecovery + pose.rearRecovery)
            let hip = base.hip + shift - Point3(0, 0.177 * depth, 0)
            return j.supportedLeg(hip, foot: base.ankle + shift + step, pitch: 0, roll: pitch)
        }
        return .init(hip: base.hip + shift, knee: base.knee + shift, ankle: base.ankle + shift, trunk: base.trunk, footPitch: heel)
    }

    func arm(_ j: MovementJoints, _ t: Float, legs: MovementJoints.Legs, other _: Bool) -> MovementJoints.Arm {
        let pose = lift(j, t)
        let shoulder = legs.torsoPoint(j.shoulder - j.hip) + Point3(0, 0.049 * pose.shrug + 0.027 * pose.overhead, 0)
        let dumbbell = movement == .bellPushPress
        let dx = (dumbbell ? 0.338 : grip) - shoulder.x
        let rackOffset: Float = movement == .cleanPull ? 0.106 * sin(.pi * pose.pull) : 0
        let dz = 0.136 + 0.055 * sin(.pi * pose.pull) + rackOffset - shoulder.z
        let drop = sqrt(max(0, j.armLength * j.armLength - dx * dx - dz * dz))
        let low = Point3(dx, -drop, dz)
        let rack = Point3(dx, 0.022, dumbbell ? 0.158 : 0.208)
        let reach = snatch ? 0.06 - shoulder.z : 0.06
        let high = Point3(dx, sqrt(max(0, j.armLength * j.armLength - dx * dx - reach * reach)), reach)
        let turn = snatch ? pose.overhead : pose.rack
        var path = simd_mix(low, snatch ? high : rack, Point3(repeating: turn))
        if !snatch {
            path = simd_mix(path, high, Point3(repeating: pose.overhead))
        }
        path.z += 0.144 * sin(.pi * turn) + (snatch ? 0 : 0.107 * sin(.pi * pose.overhead))
        if movement == .snatchBalance {
            path = simd_mix(Point3(dx, -0.026, -0.132), high, Point3(repeating: turn))
            path.z -= 0.105 * sin(.pi * turn)
        } else if pose.highPull > 0 {
            path = simd_mix(low, Point3(dx, -0.12, 0.18), Point3(repeating: pose.highPull))
        }
        let angle: Float = dumbbell || movement == .snatchBalance ? .pi : .pi / 2 * (pose.rack + pose.overhead)
        let fingers = Point3(0, -cos(angle), -sin(angle))
        let palm = Point3(0, sin(angle), -cos(angle))
        let pole: Point3 = if pose.highPull > 0 {
            [1, 0.7, -0.36]
        } else if snatch || dumbbell {
            [1, -0.24, -0.25]
        } else {
            [0.61, -0.25, 1 - 1.5 * pose.overhead]
        }
        var arm = j.anchoredArm(shoulder, shoulder + path, pole: pole, palm: palm)
        arm.fingers = fingers
        return arm
    }

    func install(_ root: SCNNode, grips: [SCNNode]) -> MovementDrive {
        if movement == .bellPushPress {
            for grip in grips {
                root.addChildNode(grip)
                grip.addChildNode(MovementEquipment.dumbbell())
            }
            return { _, _, _ in }
        }
        let bar = MovementEquipment.bar(loaded: true)
        root.addChildNode(bar)
        bar.eulerAngles.z = .pi / 2
        if movement == .cleanPull {
            for side: Float in [-1, 1] {
                let x = side * 0.493
                root.block(.steel, [0.064, 0.862, 0.063], [x, 0.431, 0.082])
                root.block(.rubber, [0.097, 0.031, 0.101], [x, 0.875, 0.082])
                root.block(.steel, [0.223, 0.052, 0.411], [x, 0.026, 0.107])
                bar.round(.rubber, 0.022, 0.044, at: [0, side * grip, 0])
                bar.block(.rubber, [0.109, 0.032, 0.014], [0.045, side * grip, 0.026])
            }
        }
        return { _, _, _ in bar.simdPosition = (grips[0].simdPosition + grips[1].simdPosition) / 2 }
    }
}
