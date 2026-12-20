//
//  MovementLowerBody.swift
//  vivobody
//
//  Resolves lower-body contacts independently on each side of the Thermal rig.
//

import simd

extension Demonstration {
    var singleWorkingLeg: Bool {
        switch self {
        case .flywheel, .gluteLever, .singleSled, .lateralLunge, .landmineLunge: true
        case .singleBar, .singleBell, .ipsiHinge, .contraHinge, .landmineHinge, .trxSingleSquat,
             .bandAnkle, .hydrant, .sideAbduct, .tableExtend, .proneCurl,
             .cuffAbduct, .bandAdduct, .cuffAdduct, .cuffExtend, .cuffFlex: true
        case .singleExtension, .singleCurl, .singleStandingCalf, .singleSeatedCalf, .straightLeg,
             .singleBridge, .singleThrust, .bandThrust, .splitSquat, .bulgarian,
             .forwardLunge, .reverseLunge, .stepUp, .loadedStep: true
        default: false
        }
    }

    var stationPitch: Float {
        switch self {
        case .legPress, .sledCalf: -.pi / 6
        case .inclineLegPress, .singleSled: -1.04
        case .hipAbduction, .hipAdduction: -.pi / 18
        default: 0
        }
    }

    var stationWrist: Point3 {
        [0.30, 0.735, 0.075 + 0.36 * sin(stationPitch)]
    }

    var stepHeight: Float {
        self == .stepUp ? 0.21 : 0.38
    }

    var sustained: Bool {
        switch self {
        case .highPlank, .lowPlank, .hollow, .wallSit, .activeHang, .passiveHang, .trxPlank,
             .pallofHold, .wallPress, .sidePlank, .trxSidePlank: true
        default: false
        }
    }
}

extension MovementJoints {
    func otherLeg(_ movement: Demonstration, _ progress: Float, stance: Legs) -> Legs {
        let shin = simd_distance(knee, ankle)
        switch movement {
        case .walkingLunge:
            return walkingLeg(progress.truncatingRemainder(dividingBy: 1), lead: progress >= 1)
        case .shrug, .cablePress:
            return splitStance(front: false)
        case .splitSquat, .bulgarian, .forwardLunge, .reverseLunge:
            return lunge(movement, progress, lead: false)
        case .stepUp, .loadedStep:
            return step(movement, progress, lead: false)
        case .singleExtension, .singleCurl, .singleSeatedCalf:
            return supportedLeg(stance.hip, foot: [0.185, ankle.y, 0.37], pitch: 0)
        case .singleStandingCalf:
            let joint = stance.hip + simd_normalize(Point3(0, -1, 0.14)) * simd_distance(hip, knee)
            return Legs(hip: stance.hip, knee: joint, ankle: joint + simd_normalize(Point3(0, -0.45, -1)) * shin,
                        trunk: stance.trunk, footPitch: 0.95)
        case .straightLeg:
            return supine(movement, 0)
        case .singleBridge, .singleThrust, .bandThrust:
            let hipFlexion = movement == .singleBridge ? stance.trunk : simd_quatf(angle: -1.42, axis: [1, 0, 0])
            let raised = hipFlexion.act(Point3(0, 0, 1))
            let joint = stance.hip + raised * simd_distance(hip, knee)
            let lower = hipFlexion.act(Point3(0, -1, 0))
            return Legs(hip: stance.hip, knee: joint, ankle: joint + lower * shin,
                        trunk: stance.trunk, footPitch: atan2(-lower.z, -lower.y) - 0.16)
        default:
            return stance
        }
    }

    func supine(_ movement: Demonstration, _ progress: Float) -> Legs {
        let table = movement == .straightLeg
        let pelvis = Point3(hip.x, table ? 0.585 : 0.133, 0)
        let angle: Float = table ? -0.073 + 1.56 * progress : 0.22
        let line = Point3(0, sin(angle), cos(angle))
        let joint = pelvis + line * simd_distance(hip, knee)
        let flat = -Float.pi / 2
        return Legs(hip: pelvis, knee: joint, ankle: joint + line * simd_distance(knee, ankle),
                    trunk: simd_quatf(angle: flat, axis: [1, 0, 0]), footPitch: flat - angle,
                    spinePivot: [0, 0.12, 0], chestRotation: table ? nil : simd_quatf(angle: flat + 0.36, axis: [1, 0, 0]))
    }

    func machineLeg(_ movement: Demonstration, _ progress: Float) -> Legs {
        let pelvis = Point3(hip.x, 0.57, 0)
        let thigh = simd_distance(hip, knee)
        let shin = simd_distance(knee, ankle)
        let trunk = simd_quatf(angle: movement.stationPitch, axis: [1, 0, 0])
        switch movement {
        case .hipAbduction, .hipAdduction:
            let yaw = (movement == .hipAbduction ? progress : 1 - progress) * .pi / 4
            let joint = pelvis + Point3(sin(yaw), 0, cos(yaw)) * thigh
            return Legs(hip: pelvis, knee: joint, ankle: joint - Point3(0, shin, 0), trunk: trunk, footYaw: yaw)
        case .seatedCalf, .singleSeatedCalf:
            let pitch = -0.19 + 0.77 * progress
            let pivot = Point3(hip.x, 0.105, 0.63)
            let foot = pivot + simd_quatf(angle: pitch, axis: [1, 0, 0]).act([0, 0.058, -0.173])
            let delta = foot - pelvis
            let radius = simd_length(delta)
            let angle = atan2(delta.y, delta.z) + acos((thigh * thigh + radius * radius - shin * shin) / (2 * thigh * radius))
            let joint = pelvis + Point3(0, sin(angle), cos(angle)) * thigh
            return Legs(hip: pelvis, knee: joint, ankle: foot, trunk: trunk, footPitch: pitch)
        case .legPress, .inclineLegPress, .sledCalf:
            let incline = movement == .inclineLegPress
            let track: Float = incline ? .pi / 4 : 0
            let flexion: Float = incline ? progress * .pi / 2 : movement == .sledCalf ? 0 : (1 - progress) * 110 * .pi / 180
            // Resolve the two segments about the sled axis without moving the pelvis or changing foot placement.
            let offset = atan2(shin * sin(flexion), thigh + shin * cos(flexion))
            let joint = pelvis + Point3(0, sin(track + offset), cos(track + offset)) * thigh
            let lower = track + offset - flexion
            let foot = joint + Point3(0, sin(lower), cos(lower)) * shin
            let extensionAngle: Float = movement == .sledCalf ? -0.17 + 0.73 * progress : 0
            return Legs(hip: pelvis, knee: joint, ankle: foot, trunk: trunk, footPitch: -.pi / 2 - track + extensionAngle)
        default:
            let curl = movement == .legCurl || movement == .singleCurl
            let pitch = -(curl ? 1 - progress : progress) * .pi / 2
            let joint = pelvis + Point3(0, 0, thigh)
            return Legs(hip: pelvis, knee: joint, ankle: joint + Point3(0, -cos(pitch), -sin(pitch)) * shin,
                        trunk: trunk, footPitch: pitch)
        }
    }

    func lunge(_ movement: Demonstration, _ progress: Float, lead: Bool) -> Legs {
        let forward = movement == .forwardLunge
        let reverse = movement == .reverseLunge
        let elevated = movement == .bulgarian
        let travel = forward || reverse ? smooth(progress, 0, 0.45) : 1
        let depth = forward || reverse ? smooth(progress, 0.32, 1) : progress
        let stride = forward ? 0.7 * (simd_distance(hip, knee) + simd_distance(knee, ankle)) : 0
        let front = stride * travel
        let lift = 0.095 * sin(.pi * travel)
        let pitch: Float = elevated ? .pi : (0.95 + (movement == .splitSquat ? 0.65 : 0.39) * depth) * travel
        let rear: Point3
        if elevated {
            rear = [hip.x, 0.397, -0.79]
        } else {
            let mark: Float = forward ? 0.21 : reverse ? 0.21 - 0.7 * simd_distance(hip, knee) * travel : -0.65
            let toe = Point3(hip.x, 0.01 + (reverse ? lift : 0), mark)
            rear = toe + simd_quatf(angle: pitch, axis: [1, 0, 0]).act([0, 0.058, -0.21])
        }
        let planted = Point3(hip.x, ankle.y + (forward ? lift : 0), front)
        let topZ: Float = forward ? 0.34 : reverse ? -0.07 : -0.21
        let bottomZ: Float = forward ? 0.29 : reverse ? 0.07 : elevated ? -0.30 : -0.46
        let z = topZ * travel + (bottomZ - topZ) * depth
        let reach = simd_distance(hip, knee) + simd_distance(knee, ankle)
        func limit(_ foot: Point3) -> Float {
            foot.y + sqrt(max(0, reach * reach - pow(foot.z - z, 2)))
        }
        let top = min(limit(planted), limit(rear), ankle.y + reach - 0.045 * travel)
        let bottom: Float = reverse ? 0.50 : forward ? 0.45 : 0.474
        let pelvis = Point3(hip.x, top + (bottom - top) * depth, z)
        return supportedLeg(pelvis, foot: lead ? planted : rear, pitch: 0, roll: lead ? 0 : pitch)
    }

    func step(_ movement: Demonstration, _ phase: Float, lead: Bool) -> Legs {
        let reset = movement == .stepUp
        let height = movement.stepHeight
        let rise = smooth(phase, 0, 0.42) - smooth(phase, 0.5, reset ? 0.78 : 1)
        let replace = reset ? smooth(phase, 0.78, 0.89) - smooth(phase, 0.89, 1) : 0
        let travel = lead ? 1 - replace : rise
        // Clear the lip before translating the foot over it, in both directions.
        let footZ = -0.32 + 0.50 * smooth(travel, 0.31, 1)
        let footY = ankle.y + height * smooth(travel, 0, 0.35) + 0.055 * sin(.pi * travel)
        let foot = Point3(hip.x, footY, footZ)
        let reach = simd_distance(hip, knee) + simd_distance(knee, ankle)
        let z = -0.225 + 0.405 * rise - 0.095 * replace
        let y = ankle.y + reach - 0.039 + (height + 0.039) * rise + 0.039 * replace
        return supportedLeg([hip.x, y, z], foot: foot, pitch: 0.09 * (1 - rise - replace))
    }

    func smooth(_ value: Float, _ start: Float, _ end: Float) -> Float {
        let t = simd_clamp((value - start) / (end - start), 0, 1)
        return t * t * (3 - 2 * t)
    }
}
