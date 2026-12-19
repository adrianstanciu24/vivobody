//
//  MovementJoints.swift
//  vivobody
//
//  Solves limb paths and support contacts in the exported anatomy model’s rest space.
//

import simd

enum Demonstration: String {
    case curl = "standing-bilateral-supinated-dumbbell-curl"
    case squat = "bodyweight-floor-squat-100-degrees"
    case press = "machine-chest-press"
    case pushUp = "push-up"
    case pullUp = "pull-up"
    case romanianDeadlift = "continuous-top-start-barbell-romanian-deadlift"
    case row = "dumbbell-bent-over-row"
    case lateralRaise = "simultaneous-bilateral-dumbbell-lateral-raise"
    case overheadPress = "standing-dumbbell-overhead-press"
    case benchPress = "barbell-bench-press"
    case hipThrust = "barbell-hip-thrust"
    case pushdown = "bilateral-straight-bar-cable-triceps-pushdown"
    case walkingLunge = "two-dumbbell-continuous-walking-lunge"

    func handDirection(forearm: Point3) -> Point3? {
        switch self {
        case .pushUp, .hipThrust: [0, 0, 1]
        case .pullUp, .overheadPress, .benchPress: [0, 1, 0]
        case .romanianDeadlift: [0, -1, 0]
        case .pushdown, .row, .lateralRaise, .walkingLunge: forearm
        default: nil
        }
    }
}

typealias Point3 = SIMD3<Float>

struct MovementJoints {
    let hip, knee, ankle, shoulder, elbow, wrist: Point3

    struct Legs {
        let hip, knee, ankle: Point3
        let trunk: simd_quatf
        var footPitch: Float = 0
    }

    struct Arm {
        let shoulder, elbow, wrist, palm: Point3
    }

    private var armLength: Float {
        simd_distance(shoulder, elbow) + simd_distance(elbow, wrist)
    }

    private var plankAnkle: Point3 {
        [hip.x, 0.216, -0.91]
    }

    private func plank(_ depth: Float) -> Legs {
        let shin = simd_distance(ankle, knee)
        let thigh = simd_distance(knee, hip)
        let length = shin + thigh + shoulder.y - hip.y
        let rise = hip.z - shoulder.z
        let height = sqrt(armLength * armLength - 0.065 * 0.065 - 0.135 * 0.135) + 0.027
        // Solve for full elbow extension at the top, pivoting around fixed ankles.
        let start = atan2(rise, length) + acos((height - plankAnkle.y) / hypot(length, rise))
        let trunk = simd_quatf(angle: start + (1.625 - start) * depth, axis: [1, 0, 0])
        let up = trunk.act(Point3(0, 1, 0))
        return Legs(hip: plankAnkle + up * (shin + thigh), knee: plankAnkle + up * shin,
                    ankle: plankAnkle, trunk: trunk, footPitch: 1.45)
    }

    /// The pole selects a point on the circle of possible elbows or knees.
    private func bend(_ origin: Point3, _ target: Point3, lengths: (Float, Float), pole: Point3) -> Point3 {
        let (a, b) = lengths
        let direction = simd_normalize(target - origin)
        let reach = simd_distance(target, origin)
        let along = (a * a - b * b + reach * reach) / (2 * reach)
        let outward = simd_normalize(pole - direction * simd_dot(direction, pole))
        return origin + direction * along + outward * sqrt(max(0, a * a - along * along))
    }

    private func supportedLeg(_ pelvis: Point3, foot: Point3, pitch: Float, roll: Float = 0) -> Legs {
        let lengths = (simd_distance(hip, knee), simd_distance(knee, ankle))
        let pole: Point3 = pitch < 0 ? [0.13, 1, 0] : [0, 0, 1]
        let joint = bend(pelvis, foot, lengths: lengths, pole: pole)
        return Legs(hip: pelvis, knee: joint, ankle: foot,
                    trunk: simd_quatf(angle: pitch, axis: [1, 0, 0]), footPitch: roll)
    }

    func walkingLeg(_ step: Float, lead: Bool) -> Legs {
        func ease(_ start: Float, _ end: Float) -> Float {
            let t = simd_clamp((step - start) / (end - start), 0, 1)
            return t * t * (3 - 2 * t)
        }
        let down = ease(0, 0.5)
        let rise = ease(0.5, 0.80)
        let landing = ease(0.80, 1)
        let height = 0.74 - 0.23 * down + 0.39 * rise - 0.16 * landing
        let swing = ease(0.54, 1)
        let pitch = lead ? 0.65 * landing : (0.65 + 0.45 * down) * (1 - swing)
        // Track the pelvis with the camera. Each toe stays on its own mark
        // until lift-off, then passes the planted foot to start the next step.
        let travel = ease(0.5, 1)
        let mark: Float = lead ? 0.5 : -0.5 + 2 * swing
        let lift: Float = lead ? 0 : 0.10 * sin(.pi * swing)
        let y = 0.01 + 0.058 * cos(pitch) + 0.21 * sin(pitch) + lift
        let z = mark - travel + 0.21 * (1 - cos(pitch)) + 0.058 * sin(pitch)
        return supportedLeg([hip.x, height, 0], foot: [hip.x, y, z], pitch: 0.08, roll: pitch)
    }

    func legs(_ movement: Demonstration, _ progress: Float) -> Legs {
        if movement == .walkingLunge {
            return walkingLeg(progress.truncatingRemainder(dividingBy: 1), lead: progress < 1)
        }
        if movement == .benchPress {
            return supportedLeg([hip.x, 0.54, 0.12], foot: [0.235, ankle.y, 0.57], pitch: -.pi / 2)
        }
        if movement == .hipThrust {
            let pitch = -0.65 - (.pi / 2 - 0.65) * progress
            let support = Point3(hip.x, 0.355, -0.42)
            let trunk = simd_quatf(angle: pitch, axis: [1, 0, 0])
            let pelvis = support - trunk.act(Point3(0, 0.43, -0.135))
            return supportedLeg(pelvis, foot: [0.18, ankle.y, 0.46], pitch: pitch)
        }
        if movement == .row {
            return legs(.romanianDeadlift, 0.68)
        }
        if movement == .pushUp {
            return plank(progress)
        }
        if movement == .pullUp {
            let reach = sqrt(armLength * armLength - 0.222 * 0.222)
            let shift = Point3(0, 0.08 + (reach + 0.026) * progress, 0)
            return Legs(hip: hip + shift, knee: knee + shift, ankle: ankle + shift,
                        trunk: simd_quatf(angle: 0, axis: [1, 0, 0]))
        }
        if movement == .romanianDeadlift {
            let foot = Point3(hip.x, ankle.y, ankle.z)
            let pitch = (6 - 10 * progress) * Float.pi / 180
            let bend = foot + Point3(0, cos(pitch), sin(pitch)) * simd_distance(ankle, knee)
            let thigh = pitch - (10 + 10 * progress) * Float.pi / 180
            let pelvis = bend + Point3(0, cos(thigh), sin(thigh)) * simd_distance(knee, hip)
            return Legs(hip: pelvis, knee: bend, ankle: foot,
                        trunk: simd_quatf(angle: progress * 96 * .pi / 180, axis: [1, 0, 0]))
        }
        let depth = movement == .squat ? progress : 0
        let seated = movement == .press
        let width: Float = movement == .squat ? 0.16 : 0.145
        let planted = Point3(width, ankle.y, seated ? 0.45 : ankle.z)
        let shinLength = simd_distance(ankle, knee)
        let thighLength = simd_distance(knee, hip)
        let forward = seated ? 0 : (5.8 + 28 * depth) * Float.pi / 180
        let dx = (hip.x - width) / (shinLength + thighLength) + 0.21 * sin(forward)
        let shin = Point3(dx, sqrt(1 - dx * dx) * cos(forward), sqrt(1 - dx * dx) * sin(forward))
        let bend = planted + shin * shinLength
        let lateral = (hip.x - bend.x) / thighLength
        let planar = sqrt(1 - lateral * lateral)
        // Solve the sagittal angle after accounting for the outward knee track.
        // Subtracting two pitch angles alone overstates flexion on a wide stance.
        let flexion = (seated ? 85 : 5 + 95 * depth) * Float.pi / 180
        let cosine = (cos(flexion) - dx * lateral) / (planar * sqrt(1 - dx * dx))
        let pitch = forward - acos(simd_clamp(cosine, -1, 1))
        let thigh = Point3(lateral, planar * cos(pitch), planar * sin(pitch))
        let lean = simd_quatf(angle: movement == .pushdown ? 0.40 : 35 * .pi / 180 * depth, axis: [1, 0, 0])
        return Legs(hip: bend + thigh * thighLength, knee: bend, ankle: planted, trunk: lean)
    }

    func arm(_ movement: Demonstration, _ progress: Float, legs: Legs) -> Arm {
        let origin = legs.hip + legs.trunk.act(shoulder - hip)
        let a = simd_distance(shoulder, elbow)
        let b = simd_distance(elbow, wrist)
        let upper: Point3
        let lower: Point3
        let palm: Point3
        switch movement {
        case .row:
            let sweep = progress * 1.98
            upper = simd_normalize(Point3(0.23, -cos(sweep), -sin(sweep)))
            lower = simd_normalize(Point3(0.23, -1, 0.17 * progress))
            palm = simd_normalize(Point3(-1, 0, 0) + lower * lower.x)
        case .lateralRaise, .walkingLunge:
            let lift = movement == .lateralRaise ? progress : 0
            let angle = 0.24 + (.pi / 2 - 0.24) * lift
            upper = [sin(angle), -cos(angle), 0]
            lower = upper
            palm = [-cos(angle), -sin(angle), 0]
        case .overheadPress:
            let start = Point3(0.17, -0.02, 0.155)
            let finish = simd_normalize(Point3(0.025, 1, 0.13)) * armLength
            let path = simd_mix(start, finish, Point3(repeating: progress))
            return anchoredArm(origin, origin + path, pole: [1, -1, 0.54], palm: [0, 0, 1])
        case .benchPress:
            let start = Point3(0.165, sqrt(armLength * armLength - 0.165 * 0.165), 0)
            let end = Point3(0.165, 0.103, 0.137)
            let path = simd_mix(start, end, Point3(repeating: progress))
            return anchoredArm(origin, origin + path, pole: [1, -0.75, 0.65], palm: [0, 0, 1])
        case .hipThrust:
            let bar = Point3(hip.x + 0.18, 0.205 + 0.43 * progress, legs.hip.z + 0.04)
            return anchoredArm(origin, bar - Point3(0, 0.03, 0.078), pole: [1, -1, 0], palm: [0, 1, 0])
        case .pushdown:
            let angle = (1 - progress) * 1.91
            upper = [0, -1, 0]
            lower = [0, -cos(angle), sin(angle)]
            palm = [0, -sin(angle), -cos(angle)]
        case .pushUp:
            let top = plank(0)
            let start = top.hip + top.trunk.act(shoulder - hip)
            let target = Point3(start.x + 0.065, 0.027, start.z - 0.135)
            return anchoredArm(origin, target, pole: [0.62, 0, -1], palm: [0, -1, 0])
        case .pullUp:
            let target = shoulder + Point3(0, 0.08 + sqrt(armLength * armLength - 0.222 * 0.222), 0.222)
            let path = simd_normalize(target - origin)
            return anchoredArm(origin, target, pole: [0.9, -path.z, path.y], palm: [0, 0, 1])
        case .romanianDeadlift:
            // Keep the shaft just in front of the knees, then follow the shins.
            let z = 0.115 - 0.10 * progress
            let dz = z - origin.z
            upper = Point3(0, -sqrt(armLength * armLength - dz * dz), dz) / armLength
            lower = upper
            palm = [0, 0, -1]
        case .curl:
            let down = Point3(sin(14 * .pi / 180), -cos(14 * .pi / 180), 0)
            let front = Point3(0, 0, 1)
            let lift = (4 + 129 * progress) * Float.pi / 180
            upper = down * cos(4 * .pi / 180) + front * sin(4 * .pi / 180)
            lower = down * cos(lift) + front * sin(lift)
            palm = front * cos(lift) - down * sin(lift)
        case .squat:
            let reach = 1 - (1 - progress) * (1 - progress)
            let angle = (10 + 76 * reach) * Float.pi / 180
            upper = simd_normalize(Point3(0.09, -cos(angle), sin(angle)))
            lower = simd_normalize(Point3(-0.13, -cos(angle + 0.12), sin(angle + 0.12)))
            palm = simd_normalize(Point3(-1, 0, 0) + lower * lower.x)
        case .press:
            let finish = simd_normalize(Point3(-0.055, -0.155, 1)) * (a + b)
            let start = Point3(0.17, finish.y, 0.15)
            let path = simd_mix(start, finish, Point3(repeating: progress))
            let joint = bend(origin, origin + path, lengths: (a, b), pole: [0.82, -0.57, 0])
            upper = simd_normalize(joint - origin)
            lower = simd_normalize(origin + path - joint)
            palm = simd_normalize(simd_cross(lower, [0, 1, 0]))
        }
        let bend = origin + upper * a
        return Arm(shoulder: origin, elbow: bend, wrist: bend + lower * b, palm: palm)
    }

    private func anchoredArm(_ origin: Point3, _ target: Point3, pole: Point3, palm: Point3) -> Arm {
        let a = simd_distance(shoulder, elbow)
        let b = simd_distance(elbow, wrist)
        let joint = bend(origin, target, lengths: (a, b), pole: pole)
        return Arm(shoulder: origin, elbow: joint, wrist: target, palm: palm)
    }
}
