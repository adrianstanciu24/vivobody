//
//  MovementEquipment.swift
//  vivobody
//
//  Builds training equipment and keeps handles, linkages and shared bars aligned to the rig.
//

import SceneKit

final class MovementEquipment {
    let grips = [SCNNode(), SCNNode()]
    private var platform: SCNNode?
    private var station: MovementStation?
    private var attachments: MovementAttachments?
    private var drive: MovementDrive?
    private let arms: [PressArm]
    private var bar: SCNNode?
    private var rollingRadius: Float?
    private var rails: SCNNode?
    private var angledGrip = false
    private var cable: SCNNode?
    private var rope: [(strand: SCNNode, stop: SCNNode)] = []
    private var outlet = Point3(0, 1.99, 0.68)

    init(_ movement: Demonstration, in root: SCNNode) {
        if movement.kneePlatform {
            let pad = SCNNode()
            pad.block(.padding, [0.43, 0.065, 0.30], [0, -0.0325, -0.07], bevel: 0.025)
            pad.block(.steel, [0.41, 0.035, 0.30], [0, -0.082, -0.07])
            for side: Float in [-1, 1] {
                let x = side * 0.245
                root.block(.steel, [0.095, 0.055, 0.85], [x, 0.028, -0.05])
                root.round(.nickel, 0.017, 1.10, at: [x, 0.56, 0.19])
                pad.block(.steel, [0.055, 0.045, 0.34], [side * 0.218, -0.085, 0.058])
                pad.round(.steel, 0.036, 0.13, at: [x, -0.08, 0.19])
            }
            let carriage = pad.flattenedClone()
            root.addChildNode(carriage)
            platform = carriage
            root.block(.steel, [movement == .assistedDip ? 0.66 : 1.17, 0.052, 0.075], [0, 0.03, -0.31])
        }
        if movement.smith {
            let guide = Self.guideRails(movement)
            root.addChildNode(guide)
            rails = guide
        }
        if movement.declined {
            root.addChildNode(Self.declineBench(rack: movement == .declineBar))
        }
        switch movement {
        case .machineRow, .machineWideRow, .singleMachineRow, .singleMachineWide, .machineReverse,
             .latPulldown, .machinePulldown, .machinePreacher, .machineTriceps:
            root.addChildNode(Self.seat(.overheadExtension))
        case .machineDip, .machineFly:
            root.addChildNode(Self.bench())
        case .singleCableRow, .singleCableWide:
            root.addChildNode(Self.seat(.cableRow))
        case .legExtension, .singleExtension, .legCurl, .singleCurl, .hipAdduction, .hipAbduction,
             .standingCalf, .singleStandingCalf, .seatedCalf, .singleSeatedCalf, .legPress, .inclineLegPress, .singleSled, .sledCalf:
            station = MovementStation(movement, in: root)
        case .tibialis, .wallSit:
            root.block(.steel, [0.78, 1.84, 0.055], [0, 0.92, -0.168])
            root.block(.rubber, [0.80, 0.065, 0.09], [0, 0.033, -0.15])
        case .straightLeg:
            root.block(.padding, [0.72, 0.075, 1.98], [0, 0.4075, 0], bevel: 0.025)
            for end: Float in [-0.72, 0.72] {
                root.block(.steel, [0.075, 0.37, 0.075], [0, 0.185, end])
                root.block(.steel, [0.66, 0.055, 0.09], [0, 0.028, end])
            }
        case .singleThrust, .bandThrust:
            root.addChildNode(Self.support(.hipThrust))
            if movement == .bandThrust {
                station = MovementStation(movement, in: root)
                for side: Float in [-1, 1] {
                    let anchor = Self.dumbbell()
                    anchor.simdPosition = [side * 0.49, 0.095, -0.08]
                    anchor.eulerAngles.x = .pi / 2
                    anchor.simdScale = Point3(repeating: 1.35)
                    root.addChildNode(anchor)
                }
            }
        case .bulgarian:
            root.block(.padding, [0.79, 0.085, 0.36], [0, 0.31, -0.90], bevel: 0.025)
            for side: Float in [-0.29, 0.29] {
                root.block(.steel, [0.055, 0.27, 0.055], [side, 0.135, -0.90])
                root.block(.steel, [0.075, 0.055, 0.39], [side, 0.0275, -0.90])
            }
        case .stepUp, .loadedStep:
            let h = movement.stepHeight
            root.block(.steel, [0.72, h - 0.022, 0.52], [0, (h - 0.022) / 2, 0.26], bevel: 0.018)
            root.block(.rubber, [0.735, 0.022, 0.53], [0, h - 0.011, 0.26])
        case .seatedDumbbell, .seatedBar, .seatedSmith, .overheadExtension, .preacher,
             .wristCurl, .reverseWrist, .cableRow, .wideCableRow:
            root.addChildNode(Self.seat(movement))
        case .smithBench, .smithIncline, .barPullover, .dumbbellPullover, .skullCrusher:
            root.addChildNode(Self.support(movement))
        default: break
        }
        switch movement {
        case .trxLowRow, .trxHighRow, .trxCurl, .trxExtension, .trxPress, .trxRollout, .trxSquat, .trxSingleSquat, .invertedRow,
             .trxPlank, .trxHamstring, .trxTuck, .trxPike, .trxPushUp, .trxClimber, .cablePress, .bandFly, .bandReverse, .cableReverse,
             .machineFly, .machineReverse, .machineRow, .machineWideRow, .singleMachineRow, .singleMachineWide,
             .singleCableRow, .singleCableWide, .machinePreacher, .machineTriceps, .machineDip, .latPulldown, .machinePulldown:
            arms = []
            attachments = MovementAttachments(movement, root: root, grips: grips)
        case .dip, .ringDip, .assistedDip:
            arms = []
            for (index, grip) in grips.enumerated() {
                root.addChildNode(grip)
                let side: Float = index == 0 ? 1 : -1
                if movement == .ringDip {
                    let ring = SCNTorus(ringRadius: 0.10, pipeRadius: 0.015)
                    ring.materials = [Finish.nickel.material()]
                    let loop = SCNNode(geometry: ring)
                    loop.eulerAngles.z = .pi / 2
                    loop.simdPosition.y = 0.10
                    grip.addChildNode(loop)
                    grip.block(.padding, [0.016, 1.04, 0.04], [0, 0.71, 0])
                } else {
                    grip.round(.steel, 0.021, 0.63).eulerAngles.x = .pi / 2
                    grip.round(.rubber, 0.023, 0.19).eulerAngles.x = .pi / 2
                    grip.block(.steel, [0.055, 1.29, 0.055], [0, -0.645, -0.29])
                    grip.block(.steel, [0.13, 0.05, 0.82], [0.035 * side, -1.27, 0])
                }
            }
        case .ezCurl, .skullCrusher:
            arms = []
            let ez = Self.angulatedBar()
            root.addChildNode(ez)
            bar = ez
            angledGrip = true
        case .squat, .pushUp, .kneePushUp, .sitUp, .bridge, .reverseCrunch, .curlUp,
             .highPlank, .lowPlank, .wallSit, .hollow, .tibialis, .singleBridge, .straightLeg, .singleThrust, .bandThrust, .stepUp,
             .legExtension, .singleExtension, .legCurl, .singleCurl, .hipAdduction, .hipAbduction,
             .standingCalf, .singleStandingCalf, .seatedCalf, .singleSeatedCalf, .legPress, .inclineLegPress, .sledCalf:
            arms = []
        case .ballSitUp, .russianTwist:
            arms = []
            let ball = SCNSphere(radius: 0.115)
            ball.materials = [Finish.rubber.material()]
            let weight = SCNNode(geometry: ball)
            let seam = SCNTorus(ringRadius: 0.114, pipeRadius: 0.002)
            seam.materials = [Finish.steel.material()]
            weight.addChildNode(SCNNode(geometry: seam))
            root.addChildNode(weight)
            bar = weight
        case .trapHigh, .trapLow, .trapSquat:
            arms = []
            let frame = Self.trapBar(rise: movement.handleRise)
            root.addChildNode(frame)
            bar = frame
            if movement == .trapHigh {
                root.block(.rubber, [2.02, 0.034, 1.03], [0, -0.017, 0])
            }
        case .goblet, .gobletPress, .overheadExtension, .dumbbellPullover:
            arms = []
            let hold = SCNNode()
            let weight = Self.dumbbell()
            weight.simdPosition.y = -0.071
            hold.addChildNode(weight)
            root.addChildNode(hold)
            bar = hold
        case .wheel, .barRollout:
            arms = []
            let roller = SCNNode()
            let axle = movement == .wheel ? Self.abWheel() : Self.bar(loaded: true)
            axle.eulerAngles.z = .pi / 2
            roller.addChildNode(axle)
            root.addChildNode(roller)
            rollingRadius = movement.rollerRadius
            bar = roller
        case .handsElevated, .feetElevated:
            arms = []
            let height = Demonstration.platformHeight
            let z: Float = movement == .handsElevated ? 0.27 : -0.94
            root.block(.steel, [0.72, height - 0.025, 0.43], [0, (height - 0.025) / 2, z], bevel: 0.025)
            root.block(.rubber, [0.74, 0.025, 0.45], [0, height - 0.0125, z])
        case .pullUp, .chinUp, .assistedPull, .assistedChin, .romanianDeadlift, .benchPress, .hipThrust, .closeBench, .inclineBench,
             .floorBar, .barRow, .underhandRow, .barCurl, .barOverhead, .backSquat, .frontSquat, .goodMorning,
             .deadlift, .sumo, .stiffLeg, .wideRow, .barBridge, .barShrug, .smithSquat, .smithRow,
             .smithBench, .smithIncline, .declineSmith, .declineBar, .seatedBar, .seatedSmith,
             .barPullover, .preacher, .reverseWrist, .wristCurl, .scapular, .hangingKnee, .hangingLeg, .activeHang, .passiveHang:
            arms = []
            let fixed = movement == .pullUp || movement == .chinUp || movement.kneePlatform || movement == .scapular
                || movement.hangingRaise || movement == .activeHang || movement == .passiveHang
            let small = movement == .wristCurl || movement == .reverseWrist || movement == .preacher
            let radius = movement == .barBridge ? Demonstration.bridgeRadius : Demonstration.plateRadius
            let shaft = Self.bar(loaded: !fixed, radius: radius)
            if movement.kneePlatform {
                for side: Float in [-1, 1] {
                    root.block(.steel, [0.058, 2.09, 0.058], [side * 0.55, 1.045, -0.31])
                    shaft.block(.steel, [0.055, 0.055, 0.39], [0, side * 0.55, -0.36])
                }
            }
            if small {
                shaft.simdScale = [0.63, 0.73, 0.63]
            }
            if movement.smith {
                for side: Float in [-1, 1] {
                    shaft.block(.steel, [0.075, 0.08, 0.115], [0, side * 0.51, 0])
                }
            }
            if movement == .barBridge {
                shaft.round(.padding, 0.043, 0.42, bevel: 0.01)
            } else if movement == .hipThrust {
                shaft.round(.padding, 0.05, 0.42, bevel: 0.01)
                root.addChildNode(Self.support(movement))
            } else if movement == .benchPress || movement == .closeBench || movement == .inclineBench {
                root.addChildNode(Self.support(movement))
            }
            shaft.eulerAngles.z = .pi / 2
            root.addChildNode(shaft)
            bar = shaft
        case .pushdown, .ropePushdown, .cableCurl, .reverseCableCurl, .ropeCurl, .uprightRow,
             .straightPulldown, .cableRow, .wideCableRow:
            arms = []
            if movement == .cableCurl || movement == .reverseCableCurl || movement == .ropeCurl || movement == .uprightRow {
                outlet.y = 0.16
            } else if movement == .cableRow || movement == .wideCableRow {
                outlet.y = movement == .cableRow ? 0.39 : 1.02
            }
            root.addChildNode(Self.pulley(outlet, seated: movement == .cableRow || movement == .wideCableRow))
            cable = root.round(.steel, 0.006, 1, sides: 12)
            if movement == .ropePushdown || movement == .ropeCurl {
                for _ in grips {
                    rope.append((root.round(.rubber, 0.015, 1, sides: 18), root.round(.steel, 0.033, 0.043)))
                }
                break
            }
            let handle = SCNNode()
            if movement == .cableRow {
                for side: Float in [-1, 1] {
                    handle.round(.rubber, 0.017, 0.18, at: [side * 0.084, 0, 0])
                    handle.block(.nickel, [0.19, 0.015, 0.025], [0, side * 0.09, 0])
                }
                handle.round(.steel, 0.012, 0.18)
                root.addChildNode(handle)
                bar = handle
                break
            }
            let width: Float = movement == .wideCableRow ? 0.439 : movement == .uprightRow ? 0.234 : 0.18
            handle.round(.nickel, 0.014, CGFloat(2 * width + 0.17))
            handle.round(.steel, 0.024, 0.048)
            for sign: Float in [-1, 1] {
                handle.round(.rubber, 0.016, 0.13, at: [0, sign * width, 0])
                handle.round(.steel, 0.023, 0.015, at: [0, sign * (width + 0.075), 0])
            }
            handle.eulerAngles.z = .pi / 2
            root.addChildNode(handle)
            bar = handle
        case .curl, .hammerCurl, .row, .lateralRaise, .frontRaise, .overheadPress, .walkingLunge,
             .splitSquat, .bulgarian, .forwardLunge, .reverseLunge, .loadedStep,
             .dumbbellBench, .inclineDumbbell, .neutralBench, .floorDumbbell, .calfRaise, .reverseFly,
             .flatFly, .proneFly, .supportedRow, .supportedWideRow, .inclineCurl, .shrug, .seatedDumbbell, .declineDumbbell:
            arms = []
            if movement == .calfRaise {
                let height = Demonstration.calfStep
                root.block(.steel, [0.6, height - 0.015, 0.29], [0, (height - 0.015) / 2, 0.246])
                root.block(.rubber, [0.61, 0.015, 0.3], [0, height - 0.0075, 0.246])
            }
            if movement == .proneFly || movement == .supportedRow || movement == .supportedWideRow {
                root.addChildNode(Self.chestSupport())
            } else if movement.dumbbellBenchPress || movement == .flatFly || movement == .inclineCurl {
                root.addChildNode(Self.support(movement))
            }
            let weight = Self.dumbbell()
            for grip in grips {
                root.addChildNode(grip)
                grip.addChildNode(weight.clone())
            }
        case .press, .machineIncline, .machineDecline, .machineOverhead:
            root.addChildNode(Self.bench())
            arms = grips.enumerated().map { index, grip in
                root.addChildNode(grip)
                return PressArm(root: root, grip: grip, side: index == 0 ? 1 : -1)
            }
        default:
            arms = []
            drive = movement.recipe?.install(root, grips: grips)
        }
    }

    func update(stance: MovementJoints.Legs, arm: MovementJoints.Arm, progress: Float) {
        drive?(stance, arm, progress)
        station?.update(stance, arm.shoulder)
        attachments?.update(stance, arm)
        platform?.simdPosition.y = stance.knee.y - 0.053
        if let bar {
            bar.simdPosition = (grips[0].simdPosition + grips[1].simdPosition) / 2
            if let rails, rails.simdPosition.z == 0 {
                rails.simdPosition.z = bar.simdPosition.z
            }
            if angledGrip {
                var axis = grips[0].simdOrientation.act(Point3(0, 1, 0))
                if axis.x < 0 {
                    axis = -axis
                }
                bar.eulerAngles.x = atan2(axis.z, axis.y)
            }
            if let rollingRadius {
                bar.eulerAngles.x = bar.simdPosition.z / rollingRadius
            }
            cable?.span(bar.simdPosition, outlet)
        } else if !rope.isEmpty {
            let center = (grips[0].simdPosition + grips[1].simdPosition) / 2
            let rise = sqrt(0.39 * 0.39 - simd_distance_squared(center, grips[0].simdPosition))
            let split = center + simd_normalize(outlet - center) * rise
            cable?.span(split, outlet)
            for (grip, branch) in zip(grips, rope) {
                let direction = simd_normalize(grip.simdPosition - split)
                let end = grip.simdPosition + direction * 0.067
                branch.strand.span(split, end)
                branch.stop.simdPosition = end
                branch.stop.simdOrientation = simd_quatf(from: [0, 1, 0], to: direction)
            }
        }
        for arm in arms {
            arm.update()
        }
    }

    private static func angulatedBar() -> SCNNode {
        let bar = SCNNode()
        for side: Float in [-1, 1] {
            let points: [Point3] = [[0, 0, 0], [0.083, -0.032, 0], [0.253, 0.032, 0], [0.35, 0, 0], [0.63, 0, 0]]
            for (a, b) in zip(points, points.dropFirst()) {
                let mirror = Point3(side, 1, 1)
                bar.round(.nickel, 0.014, 1).span(a * mirror, b * mirror)
            }
            bar.round(.rubber, 0.129, 0.046, at: [side * 0.50, 0, 0]).eulerAngles.z = .pi / 2
            bar.round(.steel, 0.063, 0.051, at: [side * 0.50, 0, 0]).eulerAngles.z = .pi / 2
        }
        return bar.flattenedClone()
    }

    private static func guideRails(_ movement: Demonstration) -> SCNNode {
        let frame = SCNNode()
        let height: Float = switch movement {
        case .smithBench, .declineSmith: 1.28
        case .smithIncline: 1.51
        case .smithRow: 1.24
        default: 1.85
        }
        for side: Float in [-1, 1] {
            let x = side * 0.51
            frame.round(.nickel, 0.017, CGFloat(height), at: [x, height / 2, 0])
            frame.block(.steel, [0.075, 0.07, 0.96], [x, 0.035, 0])
            frame.block(.steel, [0.075, 0.07, 0.10], [x, height, 0])
        }
        return frame.flattenedClone()
    }

    private static func declineBench(rack: Bool) -> SCNNode {
        let frame = SCNNode()
        let slope = simd_quatf(angle: Demonstration.decline, axis: [1, 0, 0])
        let center = Point3(0, 0.74, 0.10) + slope.act([0, -0.176, -0.26])
        frame.block(.padding, [0.31, 0.074, 1.17], center, bevel: 0.03).simdOrientation = slope
        for side: Float in [-1, 1] {
            let post = center + slope.act([0, -0.03, side * 0.49])
            frame.block(.steel, [0.065, post.y, 0.065], [0, post.y / 2, post.z])
            frame.block(.steel, [0.48, 0.05, 0.08], [0, 0.025, post.z])
            if rack {
                frame.block(.steel, [0.055, 1.22, 0.055], [side * 0.49, 0.61, -0.69])
                frame.block(.steel, [0.075, 0.06, 0.52], [side * 0.49, 0.03, -0.69])
                frame.block(.nickel, [0.065, 0.045, 0.19], [side * 0.49, 1.03, -0.62])
            }
        }
        let upper = Point3(0, 0.69, 0.49)
        let lower = Point3(0, 0.48, 0.73)
        frame.round(.steel, 0.027, 1).span(center + slope.act([0, -0.05, 0.48]), upper)
        frame.round(.steel, 0.027, 1).span(upper, lower)
        for point in [upper, lower] {
            frame.round(.padding, 0.056, 0.54, at: point).eulerAngles.z = .pi / 2
        }
        return frame.flattenedClone()
    }

    static func seat(_ movement: Demonstration) -> SCNNode {
        let frame = SCNNode()
        let cable = movement == .cableRow || movement == .wideCableRow
        let wrists = movement == .wristCurl || movement == .reverseWrist
        let z: Float = cable ? -0.42 : 0
        let width: Float = wrists ? 0.21 : 0.32
        frame.block(.padding, [width, 0.074, 0.43], [0, 0.373, z + 0.04], bevel: 0.025)
        frame.block(.steel, [0.07, 0.35, 0.07], [0, 0.175, z])
        frame.block(.steel, [0.44, 0.055, 0.40], [0, 0.0275, z])
        if cable {
            frame.block(.steel, [0.09, 0.06, 1.31], [0, 0.05, 0.22])
            frame.block(.padding, [0.52, 0.06, 0.29], [0, 0.132, 0.39])
            frame.block(.steel, [0.06, 0.10, 0.06], [0, 0.09, 0.39])
        } else if wrists {
            frame.block(.padding, [0.20, 0.074, 0.39], [0, 0.373, 0.45])
            frame.block(.padding, [0.50, 0.074, 0.29], [0, 0.373, 0.755])
            frame.block(.steel, [0.07, 0.35, 0.07], [0, 0.175, 0.77])
            frame.block(.steel, [0.45, 0.05, 0.08], [0, 0.025, 0.77])
        } else if movement == .preacher {
            for side: Float in [-1, 1] {
                frame.block(.padding, [0.135, 0.074, 0.28], [side * 0.19, 0.868, 0.015], bevel: 0.02).eulerAngles.x = 0.731
                frame.block(.steel, [0.05, 0.81, 0.05], [side * 0.19, 0.405, 0])
            }
        } else if movement != .overheadExtension {
            let tilt = simd_quatf(angle: movement.backrest, axis: [1, 0, 0])
            let center = Point3(0, 0.54, 0) + tilt.act([0, -0.176, -0.24])
            frame.block(.padding, [0.30, 0.074, 0.71], center, bevel: 0.028).simdOrientation = tilt
            frame.block(.steel, [0.07, 0.48, 0.07], [0, 0.26, -0.18])
            if movement == .seatedBar {
                for side: Float in [-1, 1] {
                    frame.block(.steel, [0.055, 1.45, 0.055], [side * 0.48, 0.725, 0.29])
                    frame.block(.nickel, [0.06, 0.04, 0.15], [side * 0.48, 1.12, 0.23])
                    frame.block(.steel, [0.12, 0.06, 0.68], [side * 0.48, 0.03, 0.29])
                }
            }
        }
        return frame.flattenedClone()
    }

    private static func pulley(_ outlet: Point3, seated: Bool) -> SCNNode {
        let frame = SCNNode()
        let height: Float = seated ? 1.39 : 2.1
        frame.block(.steel, [0.09, height, 0.09], [0, height / 2, 0.93])
        frame.block(.steel, [0.085, 0.06, 0.31], [0, outlet.y + (outlet.y < 1 ? -0.095 : 0.095), 0.80])
        frame.block(.rubber, [0.40, 0.06, 0.28], [0, 0.03, 0.93])
        let hub = outlet + Point3(0, outlet.y < 1 ? -0.018 : 0.018, 0.06)
        frame.round(.steel, 0.067, 0.064, at: hub).eulerAngles.z = .pi / 2
        frame.round(.nickel, 0.042, 0.068, at: hub).eulerAngles.z = .pi / 2
        frame.round(.rubber, 0.018, 0.078, at: hub, sides: 6).eulerAngles.z = .pi / 2
        return frame.flattenedClone()
    }

    private static func chestSupport() -> SCNNode {
        let frame = SCNNode()
        let normal = Point3(0, -cos(Demonstration.benchAngle), sin(Demonstration.benchAngle))
        let along = Point3(0, normal.z, -normal.y)
        let center = Point3(0, 0.64, -0.16) + normal * 0.147 + along * 0.235
        frame.block(.padding, [0.27, 0.074, 0.65], center, bevel: 0.03).eulerAngles.x = -Demonstration.benchAngle
        frame.block(.steel, [0.11, 0.04, 0.62], center + normal * 0.056).eulerAngles.x = -Demonstration.benchAngle
        for side: Float in [-1, 1] {
            let post = center + normal * 0.073 + along * (side * 0.245)
            frame.block(.steel, [0.058, post.y, 0.058], [0, post.y / 2, post.z])
            frame.block(.steel, [0.48, 0.05, 0.07], [0, 0.025, post.z])
        }
        return frame.flattenedClone()
    }

    static func support(_ movement: Demonstration) -> SCNNode {
        let frame = SCNNode()
        let bench = movement != .hipThrust
        let rack = movement == .benchPress || movement == .closeBench || movement == .inclineBench
        let inclined = movement.inclined || movement == .inclineCurl
        let height: Float = bench ? 0.41 : 0.355
        let center: Float = bench ? -0.19 : -0.57
        let pad: Point3 = bench ? [0.31, 0.074, 1.15] : [0.96, 0.074, 0.30]
        if inclined {
            frame.block(.padding, [0.31, 0.074, 0.32], [0, height - 0.037, 0.225], bevel: 0.03)
            let angle = movement == .inclineCurl ? .pi / 4 : Demonstration.benchAngle
            let back = Point3(0, height - 0.037 + 0.43 * sin(angle), 0.065 - 0.43 * cos(angle))
            frame.block(.padding, [0.31, 0.074, 0.86], back, bevel: 0.03).eulerAngles.x = angle
            if movement == .inclineCurl {
                frame.block(.steel, [0.055, 0.50, 0.055], [0, 0.58, -0.46])
            } else {
                frame.block(.steel, [0.055, 0.34, 0.055], [0, 0.50, -0.54])
            }
        } else {
            frame.block(.padding, pad, [0, height - 0.037, center], bevel: 0.03)
        }
        frame.block(.steel, [pad.x - 0.05, 0.03, pad.z - 0.05], [0, height - 0.089, center])
        for side: Float in [-1, 1] {
            let x: Float = bench ? 0 : side * 0.34
            let z: Float = bench ? center + side * 0.44 : center
            frame.block(.steel, [0.065, height - 0.10, 0.065], [x, (height - 0.10) / 2, z])
            frame.block(.steel, bench ? [0.44, 0.05, 0.07] : [0.07, 0.05, 0.38], [x, 0.025, z])
            if rack {
                let post = side * 0.49
                let extra: Float = inclined ? 0.26 : 0
                frame.block(.steel, [0.06, 1.17 + extra, 0.06], [post, (1.17 + extra) / 2, -0.68])
                frame.block(.steel, [0.09, 0.055, 0.48], [post, 0.028, -0.68])
                frame.block(.nickel, [0.066, 0.045, 0.15], [post, 0.966 + extra, -0.62])
                frame.block(.rubber, [0.066, 0.045, 0.025], [post, 1 + extra, -0.555])
            }
        }
        return frame.flattenedClone()
    }

    private static func abWheel() -> SCNNode {
        let wheel = SCNNode()
        wheel.round(.nickel, 0.012, 0.38)
        for sign: Float in [-1, 1] {
            wheel.round(.rubber, 0.018, 0.135, at: [0, sign * 0.119, 0])
            wheel.round(.rubber, CGFloat(Demonstration.wheel.rollerRadius), 0.038, at: [0, sign * 0.021, 0], bevel: 0.005)
            wheel.round(.steel, 0.085, 0.006, at: [0, sign * 0.042, 0])
            wheel.round(.nickel, 0.028, 0.01, at: [0, sign * 0.045, 0])
            for index in 0 ..< 6 {
                let angle = Float(index) * .pi / 3
                wheel.round(.rubber, 0.017, 0.003, at: [0.057 * cos(angle), sign * 0.046, 0.057 * sin(angle)])
            }
        }
        return wheel.flattenedClone()
    }

    private static func trapBar(rise: Float) -> SCNNode {
        let frame = SCNNode()
        func rail(_ start: Point3, _ end: Point3, radius: CGFloat = 0.017) {
            frame.round(.steel, radius, 1).span(start, end)
        }
        for side: Float in [-1, 1] {
            let sleeve = Point3(side * 0.475, -rise, 0)
            rail(sleeve, [side * 0.58, -rise, 0], radius: 0.025)
            rail([side * 0.32, -rise, -0.195], [side * 0.32, -rise, 0.195])
            if rise > 0 {
                rail([side * 0.32, 0, -0.13], [side * 0.32, 0, 0.13])
            }
            for z: Float in [-1, 1] {
                rail(sleeve, [side * 0.22, -rise, z * 0.32])
                if rise > 0 {
                    rail([side * 0.32, 0, z * 0.13], [side * 0.32, -rise, z * 0.13])
                }
            }
            rail([-0.22, -rise, side * 0.32], [0.22, -rise, side * 0.32])
        }
        let plates = SCNNode()
        installPlates(on: plates)
        let sleeves = plates.flattenedClone()
        sleeves.eulerAngles.z = .pi / 2
        sleeves.simdPosition.y = -rise
        frame.addChildNode(sleeves)
        return frame
    }

    static func bar(loaded: Bool, radius: Float = Demonstration.plateRadius) -> SCNNode {
        let bar = SCNNode()
        bar.round(.nickel, 0.014, loaded ? 1.8 : 1.14)
        for side: Float in [-1, 1] {
            bar.round(loaded ? .steel : .rubber, 0.015, 0.23, at: [0, side * 0.215, 0])
            if !loaded {
                bar.round(.steel, 0.033, 0.058, at: [0, side * 0.55, 0])
                bar.block(.steel, [0.05, 0.05, 0.27], [0, side * 0.55, -0.135])
            }
        }
        if loaded {
            installPlates(on: bar, radius: radius)
        }
        return bar.flattenedClone()
    }

    private static func installPlates(on bar: SCNNode, radius: Float = Demonstration.plateRadius) {
        for side: Float in [-1, 1] {
            bar.round(.nickel, 0.025, 0.335, at: [0, side * 0.737, 0])
            bar.round(.steel, 0.045, 0.04, at: [0, side * 0.57, 0])
            bar.round(.rubber, CGFloat(radius), 0.065, at: [0, side * 0.623, 0], bevel: 0.008)
            bar.round(.steel, 0.163, 0.068, at: [0, side * 0.623, 0])
            bar.round(.rubber, 0.15, 0.07, at: [0, side * 0.623, 0])
            bar.round(.nickel, 0.065, 0.074, at: [0, side * 0.623, 0])
            bar.round(.steel, 0.037, 0.04, at: [0, side * 0.68, 0])
        }
    }

    static func dumbbell() -> SCNNode {
        let weight = SCNNode()
        weight.round(.nickel, 0.015, 0.142)
        for sign: Float in [-1, 1] {
            weight.round(.steel, 0.023, 0.012, at: [0, sign * 0.065, 0])
            weight.round(.rubber, 0.070, 0.043, at: [0, sign * 0.0905, 0], bevel: 0.006)
            weight.round(.steel, 0.055, 0.004, at: [0, sign * 0.111, 0])
            weight.round(.rubber, 0.050, 0.004, at: [0, sign * 0.112, 0])
            weight.round(.nickel, 0.024, 0.006, at: [0, sign * 0.113, 0])
            weight.round(.steel, 0.021, 0.006, at: [0, sign * 0.114, 0])
            weight.round(.rubber, 0.009, 0.003, at: [0, sign * 0.117, 0], sides: 6)
            for y: Float in [0.082, 0.099] {
                weight.round(.steel, 0.0705, 0.002, at: [0, sign * y, 0])
            }
        }
        return weight.flattenedClone()
    }

    private static func bench() -> SCNNode {
        let frame = SCNNode()
        for x: Float in [-0.445, 0.445] {
            frame.block(.steel, [0.073, 0.065, 0.73], [x, 0.049, 0.055])
            for z: Float in [-0.255, 0.365] {
                frame.block(.rubber, [0.092, 0.04, 0.115], [x, 0.02, z])
            }
        }
        frame.block(.steel, [0.90, 0.068, 0.08], [0, 0.052, -0.19])
        frame.block(.steel, [0.90, 0.068, 0.08], [0, 0.052, 0.17])
        frame.block(.steel, [0.085, 1.13, 0.068], [0, 0.60, -0.21])
        frame.block(.steel, [0.10, 0.22, 0.10], [0, 0.19, 0.17])
        frame.block(.nickel, [0.074, 0.12, 0.074], [0, 0.314, 0.17])
        frame.round(.steel, 0.025, 0.055, at: [0, 0.255, 0.234]).eulerAngles.x = .pi / 2
        frame.block(.steel, [0.34, 0.041, 0.36], [0, 0.358, 0.168])
        frame.block(.padding, [0.39, 0.075, 0.419], [0, 0.402, 0.165], bevel: 0.035)
        frame.block(.steel, [0.264, 0.775, 0.04], [0, 0.808, -0.162])
        frame.block(.padding, [0.302, 0.80, 0.068], [0, 0.809, -0.128], bevel: 0.033)
        return frame.flattenedClone()
    }

    private struct PressArm {
        let grip: SCNNode
        let side: Float
        let pivot: Point3
        let sleeve = SCNNode()
        let piston = SCNNode()
        let bracket = SCNNode()

        init(root: SCNNode, grip: SCNNode, side: Float) {
            self.grip = grip
            self.side = side
            pivot = [side * 0.445, 0.118, -0.04]
            let joint = root.round(.steel, 0.075, 0.084, at: pivot)
            joint.eulerAngles.z = .pi / 2
            joint.round(.nickel, 0.038, 0.089)
            joint.round(.rubber, 0.021, 0.095, sides: 6)
            root.addChildNode(sleeve)
            root.addChildNode(piston)
            root.addChildNode(bracket)
            sleeve.round(.steel, 0.039, 0.55, at: [0, 0.275, 0])
            sleeve.round(.nickel, 0.041, 0.023, at: [0, 0.547, 0])
            piston.round(.nickel, 0.026, 1)
            bracket.round(.steel, 0.024, 1)
            grip.round(.rubber, 0.015, 0.174)
            for y: Float in [-0.087, 0.087] {
                grip.round(.nickel, 0.017, 0.009, at: [0, y, 0])
            }
            grip.round(.steel, 0.019, 0.043, at: [0, -0.109, 0])
        }

        func update() {
            let handle = grip.simdPosition + grip.simdOrientation.act([0, -0.11, 0])
            let end = Point3(side * 0.445, handle.y, handle.z)
            let axis = simd_normalize(end - pivot)
            sleeve.simdPosition = pivot
            sleeve.simdOrientation = simd_quatf(from: [0, 1, 0], to: axis)
            piston.span(pivot + axis * 0.54, end)
            bracket.span(handle, end + Point3(side * 0.025, 0, 0))
        }
    }
}

enum Finish {
    case steel, rubber, nickel, padding

    func material() -> SCNMaterial {
        let shade: (white: CGFloat, gloss: CGFloat, shine: CGFloat) = switch self {
        case .steel: (0.205, 0.65, 0.55)
        case .nickel: (0.39, 0.96, 0.72)
        case .rubber: (0.104, 0.16, 0.21)
        case .padding: (0.135, 0.24, 0.13)
        }
        let material = SCNMaterial()
        material.lightingModel = .blinn
        material.diffuse.contents = UIColor(white: shade.white, alpha: 1)
        material.specular.contents = UIColor(white: shade.gloss, alpha: 1)
        material.shininess = shade.shine
        return material
    }
}

extension SCNNode {
    @discardableResult
    func round(_ finish: Finish, _ radius: CGFloat, _ height: CGFloat, at center: Point3 = .zero,
               bevel: CGFloat = 0, sides: Int = 36) -> SCNNode
    {
        let geometry = SCNCylinder(radius: radius, height: height - 2 * bevel)
        geometry.radialSegmentCount = sides
        geometry.materials = [finish.material()]
        let part = SCNNode(geometry: geometry)
        if bevel > 0 {
            for sign: CGFloat in [-1, 1] {
                let lip = SCNCone(topRadius: radius - bevel, bottomRadius: radius, height: bevel)
                lip.radialSegmentCount = sides
                lip.materials = geometry.materials
                let node = SCNNode(geometry: lip)
                // Flattened clones can lose the parent transform of nested geometry.
                node.simdPosition = center + Point3(0, Float(sign * (height - bevel) / 2), 0)
                if sign < 0 {
                    node.eulerAngles.x = .pi
                }
                addChildNode(node)
            }
        }
        part.simdPosition = center
        addChildNode(part)
        return part
    }

    @discardableResult
    func block(_ finish: Finish, _ size: Point3, _ center: Point3, bevel: CGFloat = 0.009) -> SCNNode {
        let shape = SCNBox(width: CGFloat(size.x), height: CGFloat(size.y), length: CGFloat(size.z), chamferRadius: bevel)
        shape.materials = [finish.material()]
        let node = SCNNode(geometry: shape)
        node.simdPosition = center
        addChildNode(node)
        return node
    }

    func span(_ start: Point3, _ end: Point3) {
        simdPosition = (start + end) / 2
        simdOrientation = simd_quatf(from: [0, 1, 0], to: simd_normalize(end - start))
        simdScale = [1, simd_distance(start, end), 1]
    }
}
