import SceneKit

struct MovementThrow: MovementRecipe {
    let movement: Demonstration

    private var slam: Bool {
        movement == .slam || movement == .rotateSlam
    }

    private var punch: Bool {
        movement == .punchThrow
    }

    private var kneel: Bool {
        movement == .kneelThrow
    }

    private var cross: Bool {
        movement == .crossThrow
    }

    private var release: Float {
        cross ? 0.465 : kneel ? 0.335 : slam ? 0.417 : 0.37
    }

    private var receive: Float {
        cross ? 0.69 : kneel ? 0.93 : 0.79
    }

    private var wall: Float {
        cross ? 2.10 : 1.635
    }

    var camera: (target: Point3, height: Float, width: Float, elevation: Float, angle: Double) {
        if punch {
            return ([0, 0.94, 0.57], 1.13, 1.23, 0.11, 1.09)
        }
        if slam {
            return ([0, 1.03, 0.14], 1.24, 0.92, 0.13, movement == .slam ? 1.11 : 0.54)
        }
        return ([cross ? 0.773 : 0.525, kneel ? 0.70 : 0.93, 0.12], kneel ? 0.88 : 1.12, cross ? 1.61 : 1.275, 0.20, -0.41)
    }

    private func turn(_ j: MovementJoints, _ t: Float) -> Float {
        let fire = j.smooth(t, release - 0.124, release)
        let reset = j.smooth(t, receive, cross ? 0.80 : 0.988)
        if punch {
            return -0.62 + 1.28 * (fire - reset)
        }
        if movement == .rotateSlam {
            return -0.67 - 0.32 * j.smooth(t, 0, 0.26) + 1.96 * j.smooth(t, 0.26, 0.439) - 1.64 * j.smooth(t, 0.80, 1)
        }
        if movement == .slam {
            return 0
        }
        if kneel {
            return 1.13 - 1.76 * j.smooth(t, 0, 0.208) + 1.76 * fire
        }
        let start: Float = cross ? 0 : -0.54
        let load = j.smooth(t, cross ? 0.25 : 0, release - 0.124)
        return start + (-0.89 - start) * load + 2.18 * fire - (1.29 - start) * reset
    }

    private func approach(_ j: MovementJoints, _ t: Float, other: Bool) -> (hip: Float, foot: Point3) {
        let stride: Float = 0.65
        let step = other ? j.smooth(t, 0.027, 0.193) : j.smooth(t, 0.174, 0.332)
        let back = other ? j.smooth(t, 0.77, 0.875) : j.smooth(t, 0.872, 0.996)
        let swing = sin(.pi * step) + sin(.pi * back)
        let center = stride * (j.smooth(t, 0.05, 0.32) - j.smooth(t, 0.77, 1))
        let offset = stride * (step - back) * (other ? -1 : 1)
        return (center, [0.173 + offset, j.ankle.y + 0.093 * swing, (other ? 0.29 : -0.045) * swing])
    }

    func legs(_ j: MovementJoints, _ t: Float, other: Bool) -> MovementJoints.Legs {
        let yaw = turn(j, t)
        let pelvisAngle: Float = kneel ? 0 : yaw * 0.49
        let pelvis = simd_quatf(angle: pelvisAngle, axis: [0, 1, 0])
        let side: Float = other ? -1 : 1
        let mirror = Point3(side, 1, 1)
        var base: MovementJoints.Legs
        if kneel {
            base = MovementLandmine(movement: .kneelingLandmine).kneeling(j, front: other)
        } else {
            let pick = j.smooth(t, 0.568, 0.73) - j.smooth(t, 0.783, 0.954)
            let fold = j.smooth(t, 0.324, 0.48) - j.smooth(t, 0.78, 0.973)
            let height: Float = slam ? 0.919 - 0.082 * fold - 0.381 * pick : cross ? 0.753 : 0.836
            let lean: Float = slam ? 0.544 * fold + 0.745 * pick : 0.086
            let step = approach(j, t, other: other)
            let x = cross ? step.hip : 0
            let z: Float = slam ? -0.073 - 0.19 * fold : punch ? -0.064 + 0.09 * (yaw + 0.62) : -0.106
            let hip = (Point3(x, height, z) + pelvis.act([side * j.hip.x, 0, 0])) * mirror
            let foot = cross ? step.foot : Point3(0.153, j.ankle.y, punch ? (other ? 0.24 : -0.305) : 0)
            let pivot = punch ? (other ? 0 : 0.54 * (yaw + 0.62)) : yaw * 0.39
            let rotation = pelvis * simd_quatf(angle: lean, axis: [1, 0, 0])
            let pole = pelvis.act([side * 0.093, 0, 1]) * mirror
            let joint = j.bend(hip, foot, lengths: (simd_distance(j.hip, j.knee), simd_distance(j.knee, j.ankle)), pole: pole)
            base = .init(hip: hip, knee: joint, ankle: foot, trunk: rotation, footYaw: side * pivot)
        }
        if let height = movement.spineHeight {
            base.spinePivot = [-j.hip.x, height, 0]
            base.chestRotation = base.trunk * simd_quatf(angle: yaw - pelvisAngle, axis: [0, 1, 0])
        }
        return base
    }

    private var landing: Point3 {
        movement == .slam ? [0, 0.115, 0.345] : [0.494, 0.115, 0.193]
    }

    private func held(_ j: MovementJoints, _ t: Float, _ legs: MovementJoints.Legs) -> Point3 {
        let center = legs.torsoPoint(Point3(0, j.shoulder.y, j.shoulder.z) - j.hip)
        if slam {
            let lift = j.smooth(t, 0.02, 0.273)
            let drive = j.smooth(t, 0.313, 0.464)
            let angle = -0.719 + 2.16 * lift - 1.91 * drive
            let length = 0.438 + 0.128 * lift
            let arc = center + legs.chest.act([0, length * sin(angle), length * cos(angle)])
            let pick = j.smooth(t, 0.70, 0.737)
            let recover = j.smooth(t, 0.783, 0.957)
            let reset = center + legs.chest.act([0, -0.438 * sin(0.719), 0.438 * cos(0.719)])
            if t >= 0.737 {
                return simd_mix(landing, reset, Point3(repeating: recover))
            }
            return simd_mix(arc, landing, Point3(repeating: pick))
        }
        let drive = j.smooth(t, release - 0.113, release) - j.smooth(t, receive, cross ? 0.78 : 0.991)
        if punch {
            let origin = legs.torsoPoint(j.shoulder - j.hip)
            return origin + Point3(-0.017, 0.018, 0.25 + 0.423 * drive)
        }
        let ready = kneel ? 1 - j.smooth(t, 0, 0.21) + j.smooth(t, 0.22, release) : drive
        let low: Float = cross ? -0.186 : -0.374
        return center + legs.chest.act([0, low + (-0.157 - low) * ready, 0.293 + 0.281 * ready])
    }

    func arm(_ j: MovementJoints, _ t: Float, legs: MovementJoints.Legs, other: Bool) -> MovementJoints.Arm {
        let side: Float = other ? -1 : 1
        let mirror = Point3(side, 1, 1)
        let origin = legs.torsoPoint(j.shoulder * mirror - j.hip)
        if punch && other {
            let guardHand = origin + legs.chest.act([0.051, 0.059, 0.218])
            return j.anchoredArm(origin * mirror, guardHand * mirror, pole: [0, -1, 0.19], palm: [-1, 0, 0])
        }
        let center = held(j, t, legs)
        let open = j.smooth(t, release, release + 0.07) - j.smooth(t, (slam ? 0.733 : receive) - 0.11, slam ? 0.733 : receive)
        let forward = simd_normalize(center - legs.torsoPoint(Point3(0, j.shoulder.y, j.shoulder.z) - j.hip))
        let lateral = legs.chest.act([side, 0, 0])
        let target = punch ? center - Point3(0, 0, 0.156) : center + lateral * (0.137 + 0.057 * open) - forward * 0.084
        let palm: Point3 = punch ? [0, 0, 1] : -lateral
        let pole = legs.chest.act([side * 0.52, -1, -0.32])
        var arm = j.anchoredArm(origin * mirror, target * mirror, pole: pole * mirror, palm: palm * mirror)
        arm.fingers = punch ? [0, 1, 0] : forward * mirror
        if !other {
            arm.projectile = projectile(j, t, center: center)
        }
        return arm
    }

    private func projectile(_ j: MovementJoints, _ t: Float, center: Point3) -> Point3 {
        let end: Float = slam ? 0.737 : receive
        guard t >= release, t < end else { return center }
        // Sample the release once in movement time, independent of playback speed or frame history.
        let start = held(j, release, legs(j, release, other: false))
        if slam {
            let fall = simd_clamp((t - release) / (0.51 - release), 0, 1)
            return simd_mix(start, landing, Point3(repeating: fall))
        }
        let distance = wall - 0.141
        let target: Point3 = punch ? [start.x, 1.394, distance] : [distance, kneel ? 0.795 : 1.12, 0.085]
        let f = abs(2 * (t - release) / (receive - release) - 1)
        return simd_mix(target, start, Point3(repeating: f)) + Point3(0, 0.28 * f * (1 - f), 0)
    }

    func openHand(other: Bool) -> Bool {
        !punch || !other
    }

    func install(_ root: SCNNode, grips _: [SCNNode]) -> MovementDrive {
        let ball = MovementEquipment.medicineBall()
        root.addChildNode(ball)
        if slam {
            root.round(.steel, 0.177, 0.008, at: [landing.x, 0.004, landing.z])
        } else {
            let y: Float = kneel ? 0.795 : punch ? 1.394 : 1.12
            let panel = root.block(.padding, [0.052, 0.762, 0.86], punch ? [0, y, wall] : [wall, y, 0.085], bevel: 0.021)
            if punch {
                panel.eulerAngles.y = .pi / 2
            }
            for x: Float in [-0.31, 0.31] {
                panel.block(.steel, [0.049, y, 0.047], [0.029, -y / 2, x])
            }
            if cross {
                root.block(.nickel, [0.55, 0.005, 0.041], [0, 0, 0.23])
            }
            if kneel {
                root.block(.padding, [0.284, 0.022, 0.32], [0.135, 0, 0])
            }
        }
        return { _, arm, t in
            if let point = arm.projectile {
                ball.simdPosition = point
            }
            ball.eulerAngles.x = 2 * .pi * t
        }
    }
}
