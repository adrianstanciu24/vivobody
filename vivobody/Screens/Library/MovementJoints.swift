//
//  MovementJoints.swift
//  vivobody
//
//  Solves the bilateral arm and leg poses in the exported anatomy model’s rest space.
//

import simd

enum Demonstration: String {
    case curl = "standing-bilateral-supinated-dumbbell-curl"
    case squat = "bodyweight-floor-squat-100-degrees"
    case press = "machine-chest-press"
}

typealias Point3 = SIMD3<Float>

struct MovementJoints {
    let hip, knee, ankle, shoulder, elbow, wrist: Point3

    struct Legs {
        let hip, knee, ankle: Point3
        let trunk: simd_quatf
    }

    struct Arm {
        let shoulder, elbow, wrist, palm: Point3
    }

    func legs(_ movement: Demonstration, _ progress: Float) -> Legs {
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
        let lean = simd_quatf(angle: 35 * .pi / 180 * depth, axis: [1, 0, 0])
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
            // Interpolate the wrist path, not the elbow. The cosine rule gives
            // the elbow circle, and the outward/downward pole selects its plane.
            let finish = simd_normalize(Point3(-0.055, -0.155, 1)) * (a + b)
            let start = Point3(0.17, finish.y, 0.15)
            let path = simd_mix(start, finish, Point3(repeating: progress))
            let direction = simd_normalize(path)
            let reach = simd_length(path)
            let pole = Point3(0.82, -0.57, 0)
            let outward = simd_normalize(pole - direction * simd_dot(direction, pole))
            let along = (a * a - b * b + reach * reach) / (2 * reach)
            let offset = direction * along + outward * sqrt(max(0, a * a - along * along))
            upper = progress == 1 ? direction : simd_normalize(offset)
            lower = progress == 1 ? direction : simd_normalize(path - offset)
            palm = simd_normalize(simd_cross(lower, [0, 1, 0]))
        }
        let bend = origin + upper * a
        return Arm(shoulder: origin, elbow: bend, wrist: bend + lower * b, palm: palm)
    }
}
