import SceneKit

struct MovementFloorHold: MovementRecipe {
    let movement: Demonstration

    private var suspended: Bool {
        movement == .trxSidePlank
    }

    private var slope: Float {
        suspended ? 0.112 : 0.302
    }

    private var height: Float {
        suspended ? 0.433 : 0.337
    }

    var camera: (target: Point3, height: Float, width: Float, elevation: Float, angle: Double) {
        if movement == .proneTYW {
            return ([0, 0.12, 0.06], 0.64, 0.65, 1.65, .pi)
        }
        return ([0, suspended ? 0.64 : 0.31, 0], suspended ? 0.78 : 0.57, 1.08, 0.23, 0.25)
    }

    func legs(_ j: MovementJoints, _: Float, other: Bool) -> MovementJoints.Legs {
        let thigh = simd_distance(j.hip, j.knee)
        let shin = simd_distance(j.knee, j.ankle)
        if movement == .proneTYW {
            let hip = Point3(j.hip.x, 0.113, 0)
            let knee = hip + Point3(0, -0.041, -sqrt(thigh * thigh - 0.041 * 0.041))
            let ankle = knee + Point3(0, 0.01, -sqrt(shin * shin - 0.0001))
            return .init(hip: hip, knee: knee, ankle: ankle, trunk: simd_quatf(angle: .pi / 2, axis: [1, 0, 0]), footPitch: 2.9)
        }
        let sign: Float = other ? -1 : 1
        let rotation = simd_quatf(angle: -slope, axis: [0, 0, 1])
        let hip = rotation.act([sign * j.hip.x, 0, 0])
        let ankleHeight: Float = suspended ? (other ? 0.233 : 0.342) : 0.052
        let drop = ankleHeight - height - hip.x
        let stagger: Float = suspended ? 0.071 : 0.139
        let length = thigh + shin
        let line = Point3(drop, -sqrt(length * length - drop * drop - stagger * stagger), sign * stagger)
        let mirror = Point3(sign, 1, 1)
        return .init(hip: hip * mirror, knee: (hip + line * (thigh / length)) * mirror,
                     ankle: (hip + line) * mirror, trunk: rotation)
    }

    func arm(_ j: MovementJoints, _ t: Float, legs: MovementJoints.Legs, other: Bool) -> MovementJoints.Arm {
        let mirror = Point3(other ? -1 : 1, 1, 1)
        let origin = legs.torsoPoint(j.shoulder * mirror - j.hip) * mirror
        let upper = simd_distance(j.shoulder, j.elbow)
        let lower = simd_distance(j.elbow, j.wrist)
        if movement == .proneTYW {
            let seconds = t * 18
            let letter = Int(seconds / 6) % 3
            let reset = max(0, seconds.truncatingRemainder(dividingBy: 6) - 5)
            let angles: [Float] = [0, 0.82, -0.49]
            let blend = 0.5 - 0.5 * cos(.pi * reset)
            let angle = angles[letter] + (angles[(letter + 1) % 3] - angles[letter]) * blend
            let bend: Float = letter == 1 ? blend : letter == 2 ? 1 - blend : 0
            let lift = 0.01 - 0.14 * sin(.pi * reset)
            let elbow = origin + simd_normalize(Point3(cos(angle), lift / upper, sin(angle))) * upper
            let end = angle + bend * 1.91
            let wrist = elbow + Point3(cos(end), 0, sin(end)) * lower
            return .init(shoulder: origin, elbow: elbow, wrist: wrist, palm: [0, -1, 0])
        }
        if other || suspended {
            let elbow = origin + Point3(upper, 0, 0)
            let wrist = elbow + (other ? Point3(0, 0, lower) : Point3(lower, 0, 0))
            return .init(shoulder: origin, elbow: elbow, wrist: wrist, palm: other ? [1, 0, 0] : [0, 0, 1])
        }
        let bottom = legs.torsoPoint(j.shoulder * Point3(-1, 1, 1) - j.hip)
        return j.anchoredArm(origin, bottom + Point3(0.082, -0.051, 0.102), pole: [0, -1, 1], palm: [0, 0, -1])
    }

    func openHand(other _: Bool) -> Bool {
        true
    }

    func install(_ root: SCNNode, grips _: [SCNNode]) -> MovementDrive {
        if movement == .proneTYW {
            root.block(.padding, [0.62, 0.015, 1.97], [0, 0, -0.06])
            return { _, _, _ in }
        }
        let body = root.childNode(withName: "bodyPivot", recursively: false)
        body?.simdOrientation = simd_quatf(angle: .pi / 2, axis: [0, 0, 1])
        body?.simdPosition = [0, height, 0]
        root.block(.padding, [2.08, 0.016, 0.81], [0, 0, 0.07])
        guard suspended else { return { _, _, _ in } }
        root.round(.steel, 0.026, 0.51, at: [0.84, 1.99, 0.16]).eulerAngles.x = .pi / 2
        for (y, z): (Float, Float) in [(0.233, 0.075), (0.342, 0.217)] {
            root.block(.padding, [0.145, 0.018, 0.11], [0.84, y - 0.05, z])
            for x: Float in [0.772, 0.908] {
                root.block(.rubber, [0.022, 1, 0.035], .zero).span([x, y - 0.05, z], [0.84, 1.99, z])
            }
        }
        return { _, _, _ in }
    }
}
