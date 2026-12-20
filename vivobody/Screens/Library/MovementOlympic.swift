import SceneKit

struct MovementOlympic: MovementRecipe {
    let movement: Demonstration

    private var snatch: Bool {
        movement == .hangSnatch || movement == .powerSnatch || movement == .squatSnatch
    }

    private var grip: Float {
        snatch ? 0.463 : 0.245
    }

    var camera: (target: Point3, height: Float, width: Float, elevation: Float, angle: Double) {
        let overhead = snatch || movement == .pushJerk || movement == .cleanJerk || movement == .thruster || movement == .barPushPress || movement == .bellPushPress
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
    }

    private func lift(_ j: MovementJoints, _ t: Float) -> Lift {
        func ease(_ start: Float, _ end: Float) -> Float {
            j.smooth(t, start, end)
        }
        var pose = Lift()
        switch movement {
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
            let combined = movement == .cleanJerk
            let hang = movement == .hangClean || movement == .hangSnatch
            let deep = combined || movement == .squatClean || movement == .squatSnatch
            let drive: Float = combined ? 0.17 : movement == .hangClean ? 0.426 : 0.30
            let catchTime = drive + (combined ? 0.064 : 0.115)
            let stand: Float = combined ? 0.393 : 0.68
            let lower: Float = combined ? 0.81 : 0.72
            let finish: Float = combined ? 0.895 : 0.833
            let reset = ease(finish, 0.986)
            if hang {
                let start: Float = snatch ? 0.37 : 1
                let load = ease(0, snatch ? 0.205 : 0.17)
                let extend = ease(snatch ? 0.205 : 0.345, drive)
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
                pose.squat += 0.31 * (ease(0.454, 0.511) - ease(0.511, 0.552))
                pose.flight = 0.047 * sin(.pi * ease(0.541, 0.604))
                pose.split = ease(0.544, 0.604) - ease(0.663, 0.755)
                pose.overhead = ease(0.531, 0.602) - ease(0.793, 0.854)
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
        if pose.split > 0 {
            let recover = j.smooth(t, other ? 0.71 : 0.655, other ? 0.765 : 0.711)
            let travel = j.smooth(t, 0.544, 0.604) - recover
            let pitch: Float = other ? 0.93 * travel : 0
            let step = Point3(0, 0.048 * sin(.pi * recover) + 0.21 * sin(pitch), (other ? -0.425 : 0.36) * travel)
            let hip = base.hip + shift - Point3(0, 0.177 * pose.split, 0)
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
        let high = Point3(dx, sqrt(j.armLength * j.armLength - dx * dx - 0.0036), 0.06)
        let turn = snatch ? pose.overhead : pose.rack
        var path = simd_mix(low, snatch ? high : rack, Point3(repeating: turn))
        if !snatch {
            path = simd_mix(path, high, Point3(repeating: pose.overhead))
        }
        path.z += 0.144 * sin(.pi * turn) + (snatch ? 0 : 0.107 * sin(.pi * pose.overhead))
        let angle: Float = dumbbell ? .pi : .pi / 2 * (pose.rack + pose.overhead)
        let fingers = Point3(0, -cos(angle), -sin(angle))
        let palm = Point3(0, sin(angle), -cos(angle))
        let pole: Point3 = snatch || dumbbell ? [1, -0.24, -0.25] : [0.61, -0.25, 1 - 1.5 * pose.overhead]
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
