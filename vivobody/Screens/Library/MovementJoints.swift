//
//  MovementJoints.swift
//  vivobody
//
//  Solves limb paths and support contacts in the exported anatomy model’s rest space.
//

import simd

enum Demonstration: String {
    case boxJump = "box-jump-20-40-cm"
    case cleanJerk = "barbell-clean-and-jerk"
    case splitJerk = "barbell-split-jerk"
    case hangSquatClean = "barbell-hang-clean"
    case hangSquatSnatch = "barbell-hang-snatch"
    case floorCleanPull = "barbell-clean-pull"
    case snatchPull = "barbell-snatch-pull"
    case overheadSquat = "barbell-overhead-squat"
    case cleanHighPull = "barbell-clean-high-pull"
    case snatchHighPull = "barbell-snatch-high-pull"
    case snatchBalance = "barbell-snatch-balance"
    case powerCleanJerk = "barbell-power-clean-and-jerk"
    case cleanPull = "barbell-mid-thigh-clean-pull"
    case hangClean = "barbell-hang-power-clean"
    case powerClean = "barbell-power-clean"
    case squatClean = "barbell-squat-clean"
    case speedPull = "speed-pull-up"
    case pushJerk = "barbell-push-jerk"
    case chestPass = "supine-medicine-ball-chest-pass"
    case landminePower = "standing-single-arm-landmine-press-power-test"
    case pogoShuffle = "fast-pogos"
    case pogos = "stationary-pogos"
    case punchThrow = "medicine-ball-punch-throw"
    case barPushPress = "barbell-push-press"
    case bellPushPress = "dumbbell-push-press"
    case jumpRope = "jump-rope"
    case crossThrow = "crossover-to-medicine-ball-rotational-throw"
    case kneelThrow = "half-kneeling-rotational-medicine-ball-throw"
    case rotateThrow = "standing-rotational-medicine-ball-throw"
    case skaterJump = "ice-skaters-with-jump"
    case skater = "ice-skaters"
    case rotateSlam = "rotational-medicine-ball-slam"
    case slam = "standing-medicine-ball-slam"
    case hangSnatch = "barbell-hang-power-snatch"
    case powerSnatch = "barbell-power-snatch-from-floor"
    case squatSnatch = "barbell-squat-snatch"
    case landmineDrive = "alternating-landmine-squat-to-press"
    case thruster = "barbell-thruster"
    case swing = "two-hand-kettlebell-swing"
    case gluteLever = "technogym-selection-machine-glute-kickback"
    case sideLift = "fixed-leg-side-lying-lateral-trunk-lift"
    case soloMachinePress = "hammer-strength-mtssp-single-arm-shoulder-press"
    case landmineLunge = "landmine-reverse-lunge-to-knee-raise"
    case plankDrag = "plank-drag"
    case kneeTouch = "alternating-high-plank-contralateral-knee-touch"
    case hipDrop = "alternating-forearm-plank-hip-drop"
    case plankTurn = "alternating-high-plank-t-spine-rotation"
    case plankWalk = "lateral-high-plank-walk"
    case soloMachinePull = "single-arm-machine-lat-pulldown"
    case bellRotate = "kettlebell-row-and-rotate"
    case sideExternal = "side-lying-dumbbell-shoulder-external-rotation"
    case singleSled = "panatta-1fw090-single-leg-45-degree-leg-press"
    case lateralLunge = "bodyweight-lateral-lunge-60-percent-height"
    case trxClimber = "trx-mountain-climber"
    case bicycle = "alternating-supine-bicycle-crunch"
    case machineTwist = "seated-machine-torso-twist"
    case gobletPress = "two-hand-single-dumbbell-goblet-squat-to-press"
    case prisonerReach = "bodyweight-prisoner-box-squat-overhead-reach"
    case landmineRotation = "standing-two-hand-landmine-rotation"
    case russianTwist = "seated-medicine-ball-russian-twist"
    case bandTwist = "standing-band-torso-twist"
    case pallofPress = "cable-pallof-press"
    case pallofHold = "feet-together-band-pallof-hold"
    case wallPress = "isometric-wall-press-hold"
    case sidePlank = "side-plank"
    case trxSidePlank = "trx-suspended-side-plank"
    case proneTYW = "prone-tyw-hold-sequence"
    case farmerCarry = "two-dumbbell-farmer-carry"
    case suitcaseCarry = "single-dumbbell-suitcase-carry"
    case kneeWalk = "above-knee-band-side-walk"
    case ankleWalk = "ankle-band-lateral-walk"
    case soloChest = "single-arm-cable-chest-press"
    case soloOverhead = "single-arm-overhead-cable-triceps-extension"
    case soloLat = "single-arm-cable-lat-pulldown"
    case soloPush = "single-arm-pronated-cable-triceps-pushdown"
    case soloReverse = "single-arm-supinated-cable-triceps-pushdown"
    case soloRaise = "single-arm-cable-lateral-raise"
    case cuffAbduct = "standing-cable-hip-abduction"
    case bandAdduct = "supported-standing-band-hip-adduction"
    case cuffAdduct = "supported-standing-cable-hip-adduction"
    case cuffExtend = "supported-cable-ankle-cuff-hip-extension"
    case cuffFlex = "supported-standing-cable-hip-flexion"
    case bandDepress = "standing-band-scapular-depression"
    case bandRetract = "standing-band-scapular-retraction"
    case bandInternal = "standing-band-shoulder-internal-rotation"
    case cableExternal = "standing-cable-shoulder-external-rotation"
    case cableInternal = "standing-cable-shoulder-internal-rotation"
    case singleBar = "barbell-single-leg-deadlift"
    case singleBell = "kettlebell-single-leg-romanian-deadlift"
    case contraHinge = "dumbbell-single-leg-romanian-deadlift-contralateral-load"
    case ipsiHinge = "dumbbell-single-leg-romanian-deadlift-ipsilateral-load"
    case bellPress = "single-arm-standing-kettlebell-overhead-press"
    case bandAnkle = "seated-band-ankle-dorsiflexion"
    case hydrant = "quadruped-fire-hydrants-with-band"
    case sideAbduct = "bodyweight-side-lying-hip-abduction"
    case tableExtend = "prone-table-bent-knee-hip-extension"
    case proneCurl = "prone-unilateral-machine-leg-curl"
    case birdDog = "bird-dog"
    case deadBug = "dead-bug"
    case plankReach = "alternating-forearm-plank-arm-reach"
    case plankTap = "alternating-high-plank-shoulder-tap"
    case plankRow = "alternating-dumbbell-plank-row"
    case landmineRow = "landmine-t-bar-row"
    case landminePress = "standing-two-hand-landmine-press"
    case landmineSquat = "two-hand-landmine-squat"
    case singleLandmine = "standing-single-arm-landmine-press"
    case kneelingLandmine = "half-kneeling-single-arm-landmine-press"
    case landmineHinge = "landmine-single-leg-romanian-deadlift"
    case oneBench = "single-arm-dumbbell-bench-press"
    case oneStanding = "single-arm-standing-dumbbell-overhead-press"
    case oneSeated = "single-arm-seated-dumbbell-overhead-press"
    case oneKneeling = "half-kneeling-single-arm-dumbbell-press"
    case oneRaise = "single-arm-dumbbell-lateral-raise"
    case oneShrug = "single-arm-dumbbell-shrug"
    case oneRow = "single-arm-bent-over-row"
    case oneCurl = "standing-single-arm-supinated-dumbbell-curl"
    case concentration = "dumbbell-concentration-curl"
    case onePreacher = "single-arm-dumbbell-preacher-curl"
    case pronation = "seated-dumbbell-forearm-pronation"
    case supination = "seated-dumbbell-forearm-supination"
    case oneSkull = "single-arm-lying-dumbbell-triceps-extension"
    case oneOverhead = "seated-single-arm-overhead-dumbbell-triceps-extension"
    case kickback = "dumbbell-triceps-kickback"
    case insigniaBack = "life-fitness-insignia-ss-be-back-extension"
    case medxBack = "medx-isolated-lumbar-extension"
    case romanChair = "45-degree-roman-chair-back-extension"
    case machineBridge = "life-fitness-insignia-ss-glb-glute-bridge"
    case machinePullover = "hammer-strength-pl-po-plate-loaded-pullover"
    case pullThrough = "cable-pull-through"
    case ropeOverhead = "overhead-rope-cable-triceps-extension"
    case cableCrunch = "kneeling-cable-crunch"
    case bandPull = "band-assisted-pull-up"
    case pikePush = "pike-push-up"
    case stirPot = "swiss-ball-stir-the-pot"
    case trxPlank = "trx-suspended-plank"
    case trxSquat = "trx-squat"
    case trxSingleSquat = "trx-single-leg-squat"
    case trxLowRow = "trx-low-row"
    case trxHighRow = "trx-high-row"
    case trxCurl = "trx-biceps-curl"
    case trxExtension = "trx-triceps-press"
    case trxPress = "trx-chest-press"
    case trxRollout = "trx-standing-rollout"
    case trxPushUp = "trx-suspended-push-up"
    case trxTuck = "trx-knee-tuck"
    case trxPike = "trx-pike"
    case trxHamstring = "trx-hamstring-curl"
    case invertedRow = "inverted-row"
    case bandFly = "standing-band-fly"
    case bandReverse = "standing-band-reverse-fly"
    case cableReverse = "cable-rear-delt-fly"
    case machineFly = "seated-handled-lever-machine-chest-fly"
    case machineReverse = "neutral-grip-machine-reverse-fly"
    case cablePress = "standing-cable-chest-press"
    case machineDip = "ergo-fit-vector-seated-dip-press"
    case machinePreacher = "machine-preacher-curl"
    case machineTriceps = "life-fitness-pro2-seated-triceps-extension"
    case latPulldown = "cable-lat-pulldown"
    case machinePulldown = "machine-lat-pulldown"
    case machineRow = "chest-supported-machine-row"
    case machineWideRow = "chest-supported-machine-rear-delt-row"
    case singleMachineRow = "single-arm-chest-supported-machine-row"
    case singleMachineWide = "single-arm-chest-supported-machine-rear-delt-row"
    case singleCableRow = "single-arm-seated-cable-row"
    case singleCableWide = "single-arm-seated-cable-rear-delt-row"
    case activeHang = "active-dead-hang"
    case passiveHang = "passive-dead-hang"
    case wallSit = "wall-sit"
    case highPlank = "high-plank"
    case lowPlank = "plank"
    case hollow = "hollow-hold"
    case tibialis = "wall-supported-tibialis-raise"
    case standingCalf = "bilateral-standing-shoulder-pad-machine-calf-raise"
    case singleStandingCalf = "standing-unilateral-machine-calf-raise"
    case seatedCalf = "bilateral-seated-thigh-pad-machine-calf-raise"
    case singleSeatedCalf = "seated-unilateral-machine-calf-raise"
    case sledCalf = "leg-press-calf-raise"
    case legPress = "horizontal-leg-press"
    case inclineLegPress = "45-degree-incline-leg-press"
    case legExtension = "upright-bilateral-lever-machine-leg-extension"
    case singleExtension = "upright-unilateral-machine-leg-extension"
    case legCurl = "johnson-sl160-bilateral-seated-leg-curl"
    case singleCurl = "seated-unilateral-machine-leg-curl"
    case hipAbduction = "technogym-bilateral-seated-hip-abduction"
    case hipAdduction = "technogym-bilateral-seated-hip-adduction"
    case singleBridge = "single-leg-bodyweight-glute-bridge"
    case singleThrust = "bodyweight-single-leg-hip-thrust"
    case bandThrust = "banded-single-leg-hip-thrust"
    case straightLeg = "bodyweight-active-straight-leg-raise"
    case splitSquat = "two-dumbbell-stationary-split-squat"
    case bulgarian = "two-dumbbell-rear-foot-elevated-split-squat"
    case forwardLunge = "two-dumbbell-forward-lunge"
    case reverseLunge = "two-dumbbell-reverse-lunge"
    case stepUp = "bodyweight-forward-step-up-21cm"
    case loadedStep = "two-dumbbell-forward-step-up"
    case curl = "standing-bilateral-supinated-dumbbell-curl"
    case squat = "bodyweight-floor-squat-100-degrees"
    case press = "machine-chest-press"
    case machineIncline = "incline-machine-chest-press"
    case machineDecline = "decline-machine-chest-press"
    case machineOverhead = "machine-shoulder-press"
    case assistedDip = "life-fitness-pro2-assisted-dip-machine"
    case assistedPull = "assisted-pull-up-machine"
    case assistedChin = "assisted-chin-up-machine"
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
    case hammerCurl = "bilateral-dumbbell-hammer-curl"
    case barCurl = "standing-straight-bar-barbell-curl"
    case cableCurl = "supinated-straight-bar-cable-curl"
    case reverseCableCurl = "pronated-straight-bar-cable-curl"
    case frontRaise = "simultaneous-bilateral-dumbbell-front-raise"
    case chinUp = "chin-up"
    case kneePushUp = "knee-push-up"
    case handsElevated = "hands-elevated-push-up-30-48-cm"
    case feetElevated = "feet-elevated-push-up-30-48-cm"
    case barRow = "barbell-bent-over-row"
    case underhandRow = "underhand-barbell-row"
    case barOverhead = "standing-barbell-overhead-press"
    case ropePushdown = "bilateral-rope-cable-triceps-pushdown"
    case closeBench = "close-grip-barbell-bench-press"
    case inclineBench = "incline-barbell-bench-press"
    case dumbbellBench = "dumbbell-bench-press"
    case neutralBench = "neutral-grip-dumbbell-bench-press"
    case inclineDumbbell = "incline-dumbbell-bench-press"
    case floorBar = "barbell-floor-press"
    case floorDumbbell = "dumbbell-floor-press"
    case backSquat = "barbell-back-squat"
    case frontSquat = "barbell-front-squat"
    case goblet = "single-dumbbell-goblet-squat"
    case goodMorning = "barbell-good-morning"
    case deadlift = "conventional-barbell-deadlift"
    case sumo = "barefoot-dead-stop-sumo-barbell-deadlift"
    case stiffLeg = "barbell-stiff-leg-deadlift"
    case trapLow = "low-handle-trap-bar-deadlift"
    case trapHigh = "high-handle-trap-bar-deadlift"
    case trapSquat = "trap-bar-squat"
    case calfRaise = "standing-dumbbell-calf-raise"
    case reverseFly = "bent-over-dumbbell-reverse-fly"
    case wideRow = "wide-grip-barbell-rear-delt-row"
    case wheel = "kneeling-ab-wheel-rollout"
    case barRollout = "kneeling-barbell-rollout"
    case sitUp = "straight-arm-straight-leg-sit-up"
    case bridge = "bodyweight-supine-glute-bridge-90-degrees"
    case barBridge = "barbell-glute-bridge"
    case curlUp = "30-degree-curl-up"
    case reverseCrunch = "supine-reverse-crunch"
    case ballSitUp = "medicine-ball-straight-leg-sit-up"
    case flatFly = "flat-dumbbell-fly"
    case proneFly = "prone-dumbbell-reverse-fly"
    case supportedRow = "chest-supported-dumbbell-row"
    case supportedWideRow = "chest-supported-dumbbell-rear-delt-row"
    case inclineCurl = "bilateral-incline-dumbbell-curl"
    case declineBar = "decline-barbell-bench-press"
    case declineDumbbell = "decline-dumbbell-bench-press"
    case declineSmith = "decline-smith-machine-bench-press"
    case smithBench = "smith-machine-bench-press"
    case smithIncline = "incline-smith-machine-bench-press"
    case seatedDumbbell = "seated-dumbbell-overhead-press"
    case seatedBar = "seated-barbell-overhead-press"
    case seatedSmith = "seated-smith-machine-overhead-press"
    case smithSquat = "smith-machine-upper-back-squat"
    case smithRow = "smith-machine-bent-over-row"
    case barPullover = "barbell-pullover"
    case dumbbellPullover = "two-hand-single-dumbbell-pullover"
    case overheadExtension = "two-handed-dumbbell-overhead-triceps-extension"
    case skullCrusher = "ez-bar-skull-crusher"
    case ezCurl = "standing-ez-bar-curl"
    case preacher = "barbell-preacher-curl"
    case reverseWrist = "seated-barbell-reverse-wrist-curl"
    case wristCurl = "seated-barbell-wrist-curl"
    case shrug = "bilateral-dumbbell-shrug"
    case barShrug = "standing-bilateral-barbell-shrug"
    case scapular = "scapular-pull-up"
    case hangingKnee = "hanging-knee-raise"
    case hangingLeg = "hanging-straight-leg-raise"
    case dip = "bar-dip"
    case ringDip = "ring-dip"
    case ropeCurl = "neutral-rope-cable-curl"
    case uprightRow = "standing-low-cable-upright-row"
    case straightPulldown = "shoulder-width-straight-arm-cable-pulldown"
    case cableRow = "seated-cable-row"
    case wideCableRow = "wide-grip-seated-cable-rear-delt-row"
    case nordic = "nordic-curl"
    case copenhagen = "partner-supported-copenhagen-adduction"
    case wallHandstand = "wall-supported-strict-handstand-push-up"
    case flywheel = "seated-flywheel-hip-internal-rotation"

    var smith: Bool {
        switch self {
        case .declineSmith, .smithBench, .smithIncline, .seatedSmith, .smithRow, .smithSquat: true
        default: false
        }
    }

    var backrest: Float {
        (self == .seatedBar ? 80 : 85) * .pi / 180
    }

    var kneePlatform: Bool {
        self == .assistedDip || self == .assistedPull || self == .assistedChin
    }

    var hangingRaise: Bool {
        self == .hangingKnee || self == .hangingLeg
    }

    var declined: Bool {
        self == .declineBar || self == .declineDumbbell || self == .declineSmith
    }

    static let decline: Float = -.pi / 12

    var shoulderGlide: Bool {
        recipe is MovementOlympic ||
            self == .shrug || self == .barShrug || self == .scapular || self == .activeHang || self == .passiveHang
            || self == .oneStanding || self == .oneSeated || self == .oneKneeling || self == .oneShrug || self == .oneRow
            || self == .bandDepress || self == .bandRetract || self == .soloChest || self == .bellPress
            || singleArmRow || self == .machineRow || self == .machineWideRow || self == .cablePress
    }

    var spineHeight: Float? {
        switch self {
        case .crossThrow, .kneelThrow, .rotateThrow, .punchThrow, .rotateSlam: 0.15
        case .bicycle, .sideLift, .bellRotate, .hipDrop: 0.14
        case .landmineRotation, .russianTwist, .bandTwist, .machineTwist: 0.15
        case .bridge, .barBridge, .singleBridge: 0.46
        case .hollow: 0.12
        case .curlUp, .cableCrunch: 0.17
        case .insigniaBack: 0.15
        case .medxBack: 0.18
        case .reverseCrunch: 0.31
        case .ballSitUp: 0.24
        default: nil
        }
    }

    static let bridgeRadius: Float = 0.27

    static let plateRadius: Float = 0.205
    static let calfStep: Float = 0.105

    var hexBar: Bool {
        self == .trapLow || self == .trapHigh || self == .trapSquat
    }

    var handleRise: Float {
        self == .trapHigh ? 0.10 : 0
    }

    var rollerRadius: Float {
        self == .wheel ? 0.105 : Self.plateRadius
    }

    static let platformHeight: Float = 0.3048
    static let benchAngle: Float = .pi / 6

    var plantedHands: Bool {
        self == .pushUp || self == .kneePushUp || self == .handsElevated || self == .feetElevated || self == .highPlank
            || self == .trxTuck || self == .trxPike || self == .trxPushUp
    }

    var inclined: Bool {
        self == .inclineBench || self == .inclineDumbbell || self == .smithIncline
    }

    var floorPress: Bool {
        self == .floorBar || self == .floorDumbbell
    }

    var dumbbellBenchPress: Bool {
        self == .dumbbellBench || self == .neutralBench || self == .inclineDumbbell
    }

    func handDirection(forearm: Point3) -> Point3? {
        switch self {
        case .trxPlank, .trxPushUp, .trxTuck, .trxPike, .trxSquat, .cablePress,
             .machineRow, .machineWideRow, .singleMachineRow, .singleMachineWide, .singleCableRow, .singleCableWide:
            [0, 0, 1]
        case .invertedRow, .latPulldown, .machinePulldown: [0, 1, 0]
        case .machineDip: [0, -1, 0]
        case .activeHang, .passiveHang: [0, 1, 0]
        case .highPlank, .lowPlank: [0, 0, 1]
        case .legPress, .inclineLegPress, .sledCalf, .legExtension, .singleExtension, .legCurl, .singleCurl,
             .hipAbduction, .hipAdduction, .seatedCalf, .singleSeatedCalf: [0, -1, 0]
        case .smithBench, .smithIncline, .declineSmith, .declineBar, .declineDumbbell, .seatedDumbbell,
             .seatedBar, .seatedSmith, .smithSquat, .scapular, .hangingKnee, .hangingLeg: [0, 1, 0]
        case .smithRow, .dip, .ringDip, .assistedDip, .uprightRow: [0, -1, 0]
        case .assistedPull, .assistedChin, .machineOverhead: [0, 1, 0]
        case .machineIncline, .machineDecline: [0, 0, 1]
        case .wideCableRow, .cableRow: [0, 0, 1]
        case .pushUp, .kneePushUp, .handsElevated, .feetElevated, .hipThrust, .barBridge: [0, 0, 1]
        case .pullUp, .chinUp, .overheadPress, .barOverhead, .benchPress, .closeBench, .inclineBench,
             .dumbbellBench, .neutralBench, .inclineDumbbell, .floorBar, .floorDumbbell: [0, 1, 0]
        case .romanianDeadlift, .barRow, .underhandRow, .wideRow, .deadlift, .stiffLeg, .sumo,
             .trapLow, .trapHigh, .trapSquat, .wheel, .barRollout: [0, -1, 0]
        case .backSquat, .goodMorning, .goblet: [0, 1, 0]
        case .frontSquat: [0, 0, -1]
        case .curl, .squat, .press: nil
        default: forearm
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
        var footYaw: Float = 0
        var footRoll: Float = 0
        var thighTwist: Float = 0
        var spinePivot: Point3 = .zero
        var chestRotation: simd_quatf?

        var chest: simd_quatf {
            chestRotation ?? trunk
        }

        func torsoPoint(_ offset: Point3) -> Point3 {
            hip + trunk.act(spinePivot) + chest.act(offset - spinePivot)
        }
    }

    struct Arm {
        let shoulder, elbow, wrist, palm: Point3
        var fingers: Point3?
        var projectile: Point3?
    }

    var armLength: Float {
        simd_distance(shoulder, elbow) + simd_distance(elbow, wrist)
    }

    private func plank(_ movement: Demonstration, _ depth: Float) -> Legs {
        let shin = simd_distance(ankle, knee)
        let thigh = simd_distance(knee, hip)
        let kneeling = movement == .kneePushUp
        let elevation: Float = movement == .feetElevated ? Demonstration.platformHeight : movement.footStraps ? 0.25 : 0
        let surface = movement == .handsElevated ? Demonstration.platformHeight : 0
        let pivot = kneeling ? Point3(hip.x, 0.053, -0.49) : Point3(hip.x, 0.216 + elevation, -0.91)
        let length = (kneeling ? 0 : shin) + thigh + shoulder.y - hip.y
        let rise = hip.z - shoulder.z
        let height: Float = switch movement {
        case .highPlank, .trxTuck, .trxPike: armLength + 0.027
        case .lowPlank, .trxPlank: simd_distance(shoulder, elbow) + 0.043
        default: sqrt(armLength * armLength - 0.065 * 0.065 - 0.135 * 0.135) + 0.027
        }
        func pitch(_ shoulderHeight: Float) -> Float {
            atan2(rise, length) + acos((surface + shoulderHeight - pivot.y) / hypot(length, rise))
        }
        let start = pitch(height)
        let bottom = pitch(movement == .feetElevated ? 0.265 : 0.203)
        let trunk = simd_quatf(angle: start + (bottom - start) * depth, axis: [1, 0, 0])
        let up = trunk.act(Point3(0, 1, 0))
        let joint = kneeling ? pivot : pivot + up * shin
        let foot = kneeling ? pivot + Point3(0, sin(0.61), -cos(0.61)) * shin : pivot
        return Legs(hip: joint + up * thigh, knee: joint, ankle: foot, trunk: trunk, footPitch: kneeling ? 2.1 : 1.45)
    }

    /// The pole selects a point on the circle of possible elbows or knees.
    func bend(_ origin: Point3, _ target: Point3, lengths: (Float, Float), pole: Point3) -> Point3 {
        let (a, b) = lengths
        let direction = simd_normalize(target - origin)
        let reach = simd_distance(target, origin)
        let along = (a * a - b * b + reach * reach) / (2 * reach)
        let outward = simd_normalize(pole - direction * simd_dot(direction, pole))
        return origin + direction * along + outward * sqrt(max(0, a * a - along * along))
    }

    func supportedLeg(_ pelvis: Point3, foot: Point3, pitch: Float, roll: Float = 0) -> Legs {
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
        if let recipe = movement.recipe {
            return recipe.legs(self, progress, other: false)
        }
        switch movement {
        case .trxPlank, .trxPushUp:
            return plank(movement, progress)
        case .trxTuck, .trxPike:
            return suspendedLegs(movement, progress, start: plank(movement, 0))
        case .trxHamstring:
            return suspendedCurl(progress)
        case .trxLowRow, .trxHighRow, .trxCurl, .trxExtension, .trxPress, .trxRollout, .invertedRow:
            return inclinedBody(movement, progress)
        case .trxSquat:
            return stance(width: 0.17, shin: 31, thigh: -86, depth: progress, lean: 0.38)
        case .cablePress:
            return splitStance(front: true)
        case .bandFly, .bandReverse, .cableReverse:
            return legs(.squat, 0)
        case .machineFly, .machineDip:
            return legs(.press, 0)
        case .singleCableRow, .singleCableWide:
            return legs(.cableRow, 0)
        case .machineRow, .machineWideRow, .singleMachineRow, .singleMachineWide, .machineReverse,
             .machinePreacher, .machineTriceps, .latPulldown, .machinePulldown:
            return supportedLeg([hip.x, 0.54, 0], foot: [0.19, ankle.y, 0.50], pitch: movement == .machineTriceps ? 0.30 : 0)
        case .activeHang, .passiveHang:
            return legs(.scapular, movement == .activeHang ? 1 : 0)
        case .highPlank, .lowPlank:
            return plank(movement, 0)
        case .hollow, .straightLeg:
            return supine(movement, progress)
        case .wallSit:
            let joint = Point3(0.16, ankle.y + simd_distance(knee, ankle), 0.46)
            return Legs(hip: [hip.x, joint.y, 0.003], knee: joint, ankle: [joint.x, ankle.y, joint.z],
                        trunk: simd_quatf(angle: 0, axis: [1, 0, 0]))
        case .tibialis:
            let pitch = -0.32 * progress
            let foot = Point3(hip.x, 0.01, 0.31) + simd_quatf(angle: pitch, axis: [1, 0, 0]).act([0, 0.058, 0.038])
            let offset = sqrt(pow(simd_distance(hip, knee) + simd_distance(knee, ankle), 2) - foot.z * foot.z)
            let pelvis = Point3(hip.x, foot.y + offset, 0)
            return Legs(hip: pelvis, knee: foot + simd_normalize(pelvis - foot) * simd_distance(knee, ankle),
                        ankle: foot, trunk: simd_quatf(angle: 0, axis: [1, 0, 0]), footPitch: pitch)
        case .standingCalf, .singleStandingCalf:
            return legs(.calfRaise, progress)
        case .seatedCalf, .singleSeatedCalf, .legExtension, .singleExtension, .legCurl, .singleCurl,
             .hipAbduction, .hipAdduction, .legPress, .inclineLegPress, .sledCalf:
            return machineLeg(movement, progress)
        case .singleBridge:
            return floorCore(movement, progress)
        case .singleThrust, .bandThrust:
            let body = legs(.hipThrust, progress)
            let heel = Point3(0.15, 0.01, 0.42)
            let foot = heel + simd_quatf(angle: -0.28, axis: [1, 0, 0]).act([0, 0.058, 0.038])
            return supportedLeg(body.hip, foot: foot, pitch: -0.65 - (.pi / 2 - 0.65) * progress, roll: -0.28)
        case .splitSquat, .bulgarian, .forwardLunge, .reverseLunge:
            return lunge(movement, progress, lead: true)
        case .stepUp, .loadedStep:
            return step(movement, progress, lead: true)
        case .machineIncline, .machineDecline, .machineOverhead:
            return legs(.press, 0)
        case .assistedPull, .assistedChin, .assistedDip:
            let lift: Demonstration = movement == .assistedDip ? .dip : movement == .assistedChin ? .chinUp : .pullUp
            let body = legs(lift, progress)
            let foot = body.knee - Point3(0, 0, simd_distance(knee, ankle))
            return Legs(hip: body.hip, knee: body.knee, ankle: foot, trunk: body.trunk, footPitch: .pi / 2)
        case .declineBar, .declineDumbbell, .declineSmith:
            return supportedLeg([hip.x, 0.74, 0.10], foot: [0.15, 0.41, 0.64], pitch: -.pi / 2 + Demonstration.decline)
        case .smithBench, .barPullover, .dumbbellPullover, .skullCrusher:
            return legs(.benchPress, 0)
        case .smithIncline:
            return legs(.inclineBench, 0)
        case .seatedBar, .seatedDumbbell, .seatedSmith:
            return supportedLeg([hip.x, 0.54, 0], foot: [0.22, ankle.y, 0.50], pitch: movement.backrest - .pi / 2)
        case .overheadExtension, .preacher:
            return supportedLeg([hip.x, 0.54, 0], foot: [0.23, ankle.y, 0.51], pitch: 0)
        case .wristCurl, .reverseWrist:
            return supportedLeg([hip.x, 0.54, 0], foot: [0.32, ankle.y, 0.41], pitch: 1.44)
        case .cableRow, .wideCableRow:
            return supportedLeg([hip.x, 0.54, -0.42], foot: [0.16, 0.23, 0.34], pitch: 0)
        case .smithRow:
            return legs(.romanianDeadlift, 0.71)
        case .smithSquat:
            let pose = stance(width: 0.178, shin: 36, thigh: -90, depth: progress, lean: 0)
            let rack = shoulder - hip + Point3(0, 0.057, -0.064)
            let rail = pose.ankle.z + 0.06
            let pitch = asin((rail - pose.hip.z) / hypot(rack.y, rack.z)) - atan2(rack.z, rack.y)
            return Legs(hip: pose.hip, knee: pose.knee, ankle: pose.ankle,
                        trunk: simd_quatf(angle: pitch, axis: [1, 0, 0]))
        case .shrug:
            return splitStance(front: true)
        case .scapular, .hangingKnee, .hangingLeg:
            let lift = movement == .scapular ? 0.063 * progress : 0
            let pelvis = hip + Point3(0, 0.12 + lift, 0)
            let angle = movement.hangingRaise ? progress * .pi / 2 : 0
            let thigh = Point3(0, -cos(angle), sin(angle))
            let joint = pelvis + thigh * simd_distance(hip, knee)
            let shin: Point3 = movement == .hangingLeg ? thigh : [0, -1, 0]
            return Legs(hip: pelvis, knee: joint, ankle: joint + shin * simd_distance(knee, ankle),
                        trunk: simd_quatf(angle: 0, axis: [1, 0, 0]), footPitch: movement == .hangingLeg ? -angle : 0)
        case .dip, .ringDip:
            let shift = Point3(0, 0.44 - 0.255 * progress, 0)
            return Legs(hip: hip + shift, knee: knee + shift, ankle: ankle + shift,
                        trunk: simd_quatf(angle: 0.15, axis: [1, 0, 0]))
        case .deadlift, .sumo, .stiffLeg, .trapLow, .trapHigh, .trapSquat:
            return pullStance(movement, progress)
        case .backSquat, .frontSquat, .goblet:
            let back = movement == .backSquat
            return stance(width: 0.145, shin: back ? 31 : 38, thigh: -90,
                          depth: progress, lean: back ? 0.71 : 0.40)
        case .goodMorning:
            return stance(width: 0.13, shin: -5, thigh: -19, depth: progress, lean: 1.21)
        case .reverseFly, .wideRow:
            return legs(.romanianDeadlift, 0.88)
        case .wheel, .barRollout:
            return rollout(movement, progress)
        case .bridge, .barBridge, .curlUp, .reverseCrunch:
            return floorCore(movement, progress)
        case .inclineCurl:
            return supportedLeg([hip.x, 0.54, 0.146], foot: [0.235, ankle.y, 0.57], pitch: -.pi / 4)
        case .proneFly, .supportedRow, .supportedWideRow:
            return supportedLeg([hip.x, 0.64, -0.16], foot: [0.205, ankle.y, -0.78], pitch: .pi / 3)
        case .sitUp, .ballSitUp:
            let pelvis = Point3(hip.x, 0.14, -0.08)
            let ball = movement == .ballSitUp
            let pitch = (ball ? -progress * 1.46 : (progress - 1) * .pi / 2)
            let forward = simd_normalize(Point3(ball ? -0.063 : -0.04, -0.09, 1))
            let joint = pelvis + forward * simd_distance(hip, knee)
            return Legs(hip: pelvis, knee: joint, ankle: joint + forward * simd_distance(knee, ankle),
                        trunk: simd_quatf(angle: pitch, axis: [1, 0, 0]), footPitch: -.pi / 2,
                        spinePivot: [0, movement.spineHeight ?? 0, 0],
                        chestRotation: ball ? simd_quatf(angle: pitch + 0.14, axis: [1, 0, 0]) : nil)
        case .calfRaise:
            let pitch = -0.23 + 0.85 * progress
            let pivot = Point3(hip.x, Demonstration.calfStep, 0.103)
            let rotation = simd_quatf(angle: pitch, axis: [1, 0, 0])
            let foot = pivot + rotation.act(Point3(0, 0.058, -0.173))
            let joint = foot + Point3(0, simd_distance(ankle, knee), 0)
            return Legs(hip: joint + Point3(0, simd_distance(knee, hip), 0), knee: joint, ankle: foot,
                        trunk: simd_quatf(angle: 0, axis: [1, 0, 0]), footPitch: pitch)
        default: break
        }
        if movement == .walkingLunge {
            return walkingLeg(progress.truncatingRemainder(dividingBy: 1), lead: progress < 1)
        }
        if movement.floorPress {
            return supportedLeg([hip.x, 0.139, 0.12], foot: [0.18, ankle.y, 0.74], pitch: -.pi / 2)
        }
        if movement == .benchPress || movement == .closeBench || movement == .inclineBench || movement.dumbbellBenchPress || movement == .flatFly {
            let pitch = -Float.pi / 2 + (movement.inclined ? Demonstration.benchAngle : 0)
            return supportedLeg([hip.x, 0.54, 0.12], foot: [0.235, ankle.y, 0.57], pitch: pitch)
        }
        if movement == .hipThrust {
            let pitch = -0.65 - (.pi / 2 - 0.65) * progress
            let support = Point3(hip.x, 0.355, -0.42)
            let trunk = simd_quatf(angle: pitch, axis: [1, 0, 0])
            let pelvis = support - trunk.act(Point3(0, 0.43, -0.135))
            return supportedLeg(pelvis, foot: [0.18, ankle.y, 0.46], pitch: pitch)
        }
        if movement == .row || movement == .barRow || movement == .underhandRow {
            return legs(.romanianDeadlift, 0.68)
        }
        if movement.plantedHands {
            return plank(movement, progress)
        }
        if movement == .pullUp || movement == .chinUp {
            let forward: Float = movement == .chinUp ? 0.274 : 0.222
            let reach = sqrt(armLength * armLength - forward * forward)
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

    func splitStance(front: Bool) -> Legs {
        supportedLeg([hip.x, 0.89, 0], foot: [0.14, ankle.y, front ? 0.185 : -0.22], pitch: 0)
    }

    private func floorCore(_ movement: Demonstration, _ progress: Float) -> Legs {
        let flat = -Float.pi / 2
        let rest = simd_quatf(angle: flat, axis: [1, 0, 0])
        let base = Point3(hip.x, 0.139, 0)
        let height = movement.spineHeight ?? 0
        if movement == .curlUp {
            var pose = supportedLeg(base, foot: [0.155, ankle.y, 0.59], pitch: flat)
            pose.spinePivot = [0, height, 0]
            pose.chestRotation = simd_quatf(angle: flat + progress * .pi / 6, axis: [1, 0, 0])
            return pose
        }
        let loaded = movement == .barBridge
        let crunch = movement == .reverseCrunch
        let tilt: Float = (crunch ? 0.44 : loaded ? 0.201 : 0.28) * progress
        let trunk = simd_quatf(angle: flat - tilt, axis: [1, 0, 0])
        let pivot = Point3(0, height, crunch ? 0 : -0.12)
        var pelvis = base + rest.act(pivot) - trunk.act(pivot)
        let thigh = simd_distance(hip, knee)
        let shin = simd_distance(knee, ankle)
        if crunch {
            let joint = pelvis + trunk.act([0, 0, thigh])
            return Legs(hip: pelvis, knee: joint, ankle: joint + trunk.act([0, -shin, 0]),
                        trunk: trunk, footPitch: flat - tilt, spinePivot: pivot, chestRotation: rest)
        }
        let width: Float = 0.16
        let radiusSquared = thigh * thigh + shin * shin - pow(width - hip.x, 2)
        var foot = Point3(width, ankle.y, 0.677)
        if !loaded {
            // A fixed right knee puts the hip on a sphere around the planted ankle.
            foot.z = sqrt(radiusSquared - pow(base.y - ankle.y, 2))
            pelvis.z = foot.z - sqrt(radiusSquared - pow(pelvis.y - ankle.y, 2))
        }
        var pose = supportedLeg(pelvis, foot: foot, pitch: flat - tilt)
        pose.spinePivot = pivot
        pose.chestRotation = rest
        return pose
    }

    func arm(_ movement: Demonstration, _ progress: Float, legs: Legs) -> Arm {
        var origin = legs.torsoPoint(shoulder - hip)
        let a = simd_distance(shoulder, elbow)
        let b = simd_distance(elbow, wrist)
        let upper: Point3
        let lower: Point3
        let palm: Point3
        switch movement {
        case .trxLowRow, .trxHighRow, .trxCurl, .trxExtension, .trxPress, .trxRollout, .invertedRow, .trxSquat:
            return suspensionArm(movement, progress, legs: legs)
        case .trxHamstring:
            return arm(.bridge, 0, legs: legs)
        case .trxPlank, .trxTuck, .trxPike:
            return arm(movement == .trxPlank ? .lowPlank : .highPlank, 0, legs: legs)
        case .bandFly, .bandReverse, .cableReverse, .machineFly, .machineReverse:
            return flyArm(movement, progress, origin: origin)
        case .machineRow, .machineWideRow, .singleMachineRow, .singleMachineWide, .singleCableRow, .singleCableWide,
             .machineDip, .machinePreacher, .machineTriceps, .latPulldown, .machinePulldown, .cablePress:
            return stationArm(movement, progress, origin: origin)
        case .activeHang, .passiveHang:
            return arm(.scapular, movement == .activeHang ? 1 : 0, legs: legs)
        case .highPlank, .lowPlank:
            upper = [0, -1, 0]
            lower = movement == .highPlank ? upper : simd_normalize([0, -0.065, 1])
            palm = [0, -1, 0]
        case .hollow:
            upper = legs.chest.act([0, 1, 0])
            lower = upper
            palm = [-1, 0, 0]
        case .singleBridge, .straightLeg:
            return arm(.bridge, 0, legs: legs)
        case .singleThrust, .bandThrust:
            let target = legs.torsoPoint([0.16, 0.23, 0.14])
            return anchoredArm(origin, target, pole: [0.65, -1, 0], palm: [-1, 0, 0])
        case .legPress, .inclineLegPress, .sledCalf, .legExtension, .singleExtension, .legCurl, .singleCurl,
             .hipAbduction, .hipAdduction, .seatedCalf, .singleSeatedCalf:
            return anchoredArm(origin, movement.stationWrist, pole: [0.58, 0, -1], palm: [-1, 0, 0])
        case .wallSit, .tibialis, .standingCalf, .singleStandingCalf, .stepUp,
             .splitSquat, .bulgarian, .forwardLunge, .reverseLunge, .loadedStep:
            return arm(.walkingLunge, 0, legs: legs)
        case .smithBench, .smithIncline, .declineBar, .declineSmith, .declineDumbbell:
            let dumbbell = movement == .declineDumbbell
            let press = movement.declined ? progress : 1 - progress
            let width: Float = dumbbell ? 0.012 : 0.165
            let z: Float = movement.inclined ? 0.126 : movement.declined ? 0.092 : 0.14
            let offset: Float = movement.smith ? z : 0
            let top = Point3(width, sqrt(armLength * armLength - width * width - offset * offset), offset)
            let bottom = Point3(0.165, movement.inclined ? 0.057 : movement.declined ? 0.139 : 0.103, z)
            let path = simd_mix(bottom, top, Point3(repeating: press))
            return anchoredArm(origin, origin + path, pole: [1, -0.86, 0.60], palm: [0, 0, 1])
        case .seatedBar, .seatedSmith, .seatedDumbbell:
            let pair = movement == .seatedDumbbell
            let dx: Float = pair ? 0.035 : 0.058
            let z: Float = movement == .seatedSmith ? 0.225 : 0.10
            let top = Point3(dx, sqrt(armLength * armLength - dx * dx - z * z), z)
            let bottom: Point3 = pair ? [0.17, -0.024, 0.146] : [dx, -0.108, 0.225]
            var path = simd_mix(bottom, top, Point3(repeating: progress))
            if movement == .seatedBar {
                path.z = 0.225 - 0.125 * max(0, (progress - 0.55) / 0.45)
            }
            return anchoredArm(origin, origin + path, pole: [1, -1, 0.42], palm: [0, 0, 1])
        case .smithSquat:
            return rackArm(.backSquat, origin: origin, trunk: legs.trunk)
        case .smithRow:
            let dz: Float = -0.149
            let start = sqrt(armLength * armLength - dz * dz)
            let path = Point3(0, -start + (start - 0.148) * progress, dz)
            return anchoredArm(origin, origin + path, pole: [0.39, 0, -1], palm: [0, 0, -1])
        case .barPullover, .dumbbellPullover, .straightPulldown:
            let down = movement == .straightPulldown
            let angle = down ? -0.66 - 2.04 * progress : 1.54 * progress
            let lateral: Float = movement == .dumbbellPullover ? -0.157 : 0
            upper = simd_normalize([lateral, cos(angle), -sin(angle)])
            let bend: Float = down ? -0.12 : 0.14
            lower = simd_normalize([lateral, cos(angle + bend), -sin(angle + bend)])
            palm = movement == .dumbbellPullover ? [-1, 0, 0] : [0, -lower.z, lower.y]
        case .overheadExtension:
            let angle = 2.20 * (1 - progress)
            upper = simd_normalize([-0.17, 1, -0.34])
            lower = simd_normalize([-0.17, cos(angle + 0.33), -sin(angle + 0.33)])
            palm = [-1, 0, 0]
        case .skullCrusher:
            let angle = 1.81 * progress
            upper = [0, 1, 0]
            lower = [0, cos(angle), -sin(angle)]
            palm = [-0.38, sin(angle), cos(angle)]
        case .ezCurl, .preacher, .ropeCurl:
            let supported = movement == .preacher
            let start: Float = supported ? 0.84 : 0.24
            let angle = start + (supported ? 1.69 : 2.13) * progress
            upper = [0, -cos(start), sin(start)]
            lower = [0, -cos(angle), sin(angle)]
            palm = movement == .ropeCurl ? [-1, 0, 0] : [movement == .ezCurl ? -0.38 : 0, sin(angle), cos(angle)]
        case .wristCurl, .reverseWrist:
            let drop = origin.y - 0.458
            upper = [0, -drop / a, sqrt(a * a - drop * drop) / a]
            lower = [0, 0, 1]
            palm = movement == .wristCurl ? [0, 1, 0] : [0, -1, 0]
        case .shrug, .barShrug:
            origin.y += 0.065 * progress
            upper = simd_normalize(movement == .shrug ? [0.22, -1, 0] : [0, -1, 0.38])
            lower = upper
            palm = movement == .shrug ? [-1, -0.22, 0] : [0, -upper.z, upper.y]
        case .scapular, .hangingKnee, .hangingLeg:
            if movement == .scapular {
                origin.y += 0.035 - 0.063 * progress
            }
            upper = simd_normalize([0.11, 1, 0.16])
            lower = upper
            palm = [0, 0, 1]
        case .dip, .ringDip, .assistedDip:
            let dx: Float = 0.114
            let height = sqrt(armLength * armLength - dx * dx)
            let target = origin + Point3(dx, -height + 0.255 * progress, 0)
            return anchoredArm(origin, target, pole: [0.18, 0, -1], palm: [-1, 0, 0])
        case .uprightRow:
            let angle = 0.15 + (.pi / 2 - 0.15) * progress
            let z: Float = 0.35
            let side = sqrt(1 - z * z)
            upper = [side * sin(angle), -side * cos(angle), z]
            let dx = (0.055 - upper.x * a) / b
            lower = [dx, -sqrt(1 - dx * dx - z * z), z]
            palm = [0, 0, -1]
        case .cableRow, .wideCableRow:
            let wide = movement == .wideCableRow
            origin.z += 0.04 - 0.061 * progress
            let dx: Float = wide ? 0.26 : -0.065
            let dy: Float = wide ? 0 : -0.18
            let reach = sqrt(armLength * armLength - dx * dx - dy * dy)
            let path = Point3(dx, dy, reach + (0.23 - reach) * progress)
            return anchoredArm(origin, origin + path, pole: wide ? [1, 0, 0] : [0.34, -0.28, -1], palm: wide ? [0, -1, 0] : [-1, 0, 0])
        case .bridge, .reverseCrunch:
            let spread: Float = movement == .bridge ? 0.27 : 1.13
            upper = simd_normalize([sin(spread), -0.11, cos(spread)])
            lower = simd_normalize([sin(spread), -0.06, cos(spread)])
            palm = [0, -1, 0]
        case .barBridge:
            let bar = legs.hip + Point3(0.18, Demonstration.bridgeRadius - 0.139, 0.04)
            return anchoredArm(origin, bar - Point3(0, 0.03, 0.078), pole: [1, -0.12, 0], palm: [0, 1, 0])
        case .curlUp:
            upper = legs.chest.act(simd_normalize([0.32, -1, 0.65]))
            lower = legs.chest.act(simd_normalize([0.11, -1, 0.65]))
            palm = legs.chest.act([0, 0, -1])
        case .ballSitUp:
            let target = legs.torsoPoint([0.115 - hip.x, 0.405, 0.16])
            return anchoredArm(origin, target, pole: legs.chest.act([0.42, -1, 0]), palm: [-1, 0, 0])
        case .inclineCurl:
            let down = simd_normalize(Point3(0.38, -1, 0))
            let lift = 0.08 + 2.15 * progress
            upper = down
            lower = down * cos(lift) + Point3(0, 0, sin(lift))
            palm = Point3(0, 0, cos(lift)) - down * sin(lift)
        case .flatFly, .proneFly:
            let flat = movement == .flatFly
            let angle = (flat ? -0.015 : 0.14) * (1 - progress) + .pi / 2 * progress
            let normal = legs.trunk.act([0, 0, 1])
            upper = Point3(sin(angle), 0, 0) + normal * cos(angle)
            lower = Point3(sin(angle - 0.20), 0, 0) + normal * cos(angle - 0.20)
            palm = Point3(-cos(angle - 0.20), 0, 0) + normal * sin(angle - 0.20)
        case .supportedRow, .supportedWideRow:
            let wide = movement == .supportedWideRow
            origin += legs.trunk.act([0, 0, 0.032 - 0.055 * progress])
            let sweep = progress * (wide ? .pi / 2 : 1.22)
            let path: Point3 = wide ? [1, 0, 0] : [0, 0, -1]
            upper = simd_normalize(Point3(0.30, -cos(sweep), 0) + path * sin(sweep))
            lower = [0, -1, 0]
            palm = [-1, 0, 0]
        case .deadlift, .sumo, .stiffLeg, .trapLow, .trapHigh, .trapSquat:
            let goal = wristLine(movement, progress)
            let dx = goal.x - origin.x
            let dz = goal.z - origin.z
            upper = Point3(dx, -sqrt(armLength * armLength - dx * dx - dz * dz), dz) / armLength
            lower = upper
            palm = movement.hexBar ? [-1, 0, 0] : [0, 0, -1]
        case .backSquat, .goodMorning, .frontSquat, .goblet:
            return rackArm(movement, origin: origin, trunk: legs.trunk)
        case .wideRow:
            let start = Point3(0.258, -sqrt(armLength * armLength - 0.258 * 0.258), 0)
            let path = simd_mix(start, Point3(0.258, -0.095, -0.055), Point3(repeating: progress))
            return anchoredArm(origin, origin + path, pole: [1, 0.6, 0], palm: [0, 0, -1])
        case .reverseFly:
            let angle = 0.06 + (.pi / 2 - 0.06) * progress
            upper = [sin(angle), -cos(angle), 0]
            lower = [sin(angle - 0.17), -cos(angle - 0.17), 0]
            palm = [lower.y, -lower.x, 0]
        case .sitUp:
            upper = [0, 1, 0]
            lower = upper
            palm = [-1, 0, 0]
        case .wheel, .barRollout:
            let dx = rollerGrip(movement) - origin.x
            let dy = movement.rollerRadius + 0.078 - origin.y
            upper = Point3(dx, dy, sqrt(max(0, armLength * armLength - dx * dx - dy * dy))) / armLength
            lower = upper
            palm = [0, 0, -1]
        case .frontRaise:
            let angle = progress * .pi / 2
            upper = simd_normalize(Point3(0.24, -cos(angle), sin(angle)))
            lower = upper
            palm = simd_normalize(Point3(-1, 0, 0) + lower * lower.x)
        case .barRow, .underhandRow:
            let underhand = movement == .underhandRow
            let start = Point3(0, -armLength, 0)
            let end = Point3(0, underhand ? -0.165 : -0.115, underhand ? -0.178 : -0.038)
            let path = simd_mix(start, end, Point3(repeating: progress))
            return anchoredArm(origin, origin + path, pole: [0.32, 0, -1], palm: [0, 0, underhand ? 1 : -1])
        case .barOverhead:
            let finish = sqrt(armLength * armLength - 0.054 * 0.054 - 0.05 * 0.05)
            let clear = simd_clamp((progress - 0.52) / 0.48, 0, 1)
            let forward = 0.228 - 0.178 * clear * clear * (3 - 2 * clear)
            let path = Point3(0.054, -0.12 + (finish + 0.12) * progress, forward)
            return anchoredArm(origin, origin + path, pole: [0.6, -1, 0.62], palm: [0, 0, 1])
        case .row:
            let sweep = progress * 1.98
            upper = simd_normalize(Point3(0.23, -cos(sweep), -sin(sweep)))
            lower = simd_normalize(Point3(0.23, -1, 0.17 * progress))
            palm = simd_normalize(Point3(-1, 0, 0) + lower * lower.x)
        case .lateralRaise, .walkingLunge, .calfRaise:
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
        case .benchPress, .closeBench, .inclineBench, .dumbbellBench, .neutralBench, .inclineDumbbell, .floorBar, .floorDumbbell:
            return benchArm(movement, progress, origin: origin)
        case .hipThrust:
            let bar = Point3(hip.x + 0.18, 0.205 + 0.43 * progress, legs.hip.z + 0.04)
            return anchoredArm(origin, bar - Point3(0, 0.03, 0.078), pole: [1, -1, 0], palm: [0, 1, 0])
        case .ropePushdown:
            let angle = (1 - progress) * 1.76 + 0.24
            upper = simd_normalize(Point3(0.18, -1, 0.24))
            lower = simd_normalize(Point3(0.18, -cos(angle), sin(angle)))
            palm = simd_normalize(Point3(-1, 0, 0) + lower * lower.x)
        case .pushdown:
            let angle = (1 - progress) * 1.91
            upper = [0, -1, 0]
            lower = [0, -cos(angle), sin(angle)]
            palm = [0, -sin(angle), -cos(angle)]
        case .pushUp, .handsElevated, .feetElevated, .kneePushUp, .trxPushUp:
            let top = plank(movement, 0)
            let start = top.hip + top.trunk.act(shoulder - hip)
            let height = movement == .handsElevated ? Demonstration.platformHeight : 0
            let target = Point3(start.x + 0.065, height + 0.027, start.z - 0.135)
            return anchoredArm(origin, target, pole: [0.62, 0, -1], palm: [0, -1, 0])
        case .pullUp, .chinUp, .assistedPull, .assistedChin:
            let chin = movement == .chinUp || movement == .assistedChin
            let forward: Float = chin ? 0.274 : 0.222
            let target = shoulder + Point3(0, 0.08 + sqrt(armLength * armLength - forward * forward), forward)
            let path = simd_normalize(target - origin)
            return anchoredArm(origin, target, pole: [chin ? 0.32 : 0.9, -path.z, path.y], palm: [0, 0, chin ? -1 : 1])
        case .romanianDeadlift:
            // Keep the shaft just in front of the knees, then follow the shins.
            let z = 0.115 - 0.10 * progress
            let dz = z - origin.z
            upper = Point3(0, -sqrt(armLength * armLength - dz * dz), dz) / armLength
            lower = upper
            palm = [0, 0, -1]
        case .barCurl, .cableCurl, .reverseCableCurl:
            let reverse = movement == .reverseCableCurl
            let start: Float = reverse ? 0.36 : 0.27
            let angle = start + 2.15 * progress
            upper = [0, -cos(start), sin(start)]
            lower = [0, -cos(angle), sin(angle)]
            palm = Point3(0, sin(angle), cos(angle)) * (reverse ? -1 : 1)
        case .curl, .hammerCurl:
            let down = Point3(sin(14 * .pi / 180), -cos(14 * .pi / 180), 0)
            let front = Point3(0, 0, 1)
            let lift = (4 + 129 * progress) * Float.pi / 180
            upper = down * cos(4 * .pi / 180) + front * sin(4 * .pi / 180)
            lower = down * cos(lift) + front * sin(lift)
            palm = movement == .hammerCurl ? Point3(down.y, -down.x, 0) : front * cos(lift) - down * sin(lift)
        case .squat:
            let reach = 1 - (1 - progress) * (1 - progress)
            let angle = (10 + 76 * reach) * Float.pi / 180
            upper = simd_normalize(Point3(0.09, -cos(angle), sin(angle)))
            lower = simd_normalize(Point3(-0.13, -cos(angle + 0.12), sin(angle + 0.12)))
            palm = simd_normalize(Point3(-1, 0, 0) + lower * lower.x)
        case .machineOverhead:
            let start = Point3(0.16, 0.015, 0.16)
            let finish = simd_normalize(Point3(0.02, 1, 0.19)) * armLength
            let path = simd_mix(start, finish, Point3(repeating: progress))
            return anchoredArm(origin, origin + path, pole: [0.55, -1, -0.6], palm: [-1, 0, 0])
        case .machineIncline, .machineDecline:
            let incline = movement == .machineIncline
            let start = Point3(0.16, incline ? -0.05 : -0.15, 0.14)
            let angle: Float = incline ? .pi / 6 : -.pi / 12
            let direction = Point3(0, sin(angle), cos(angle))
            // Intersect the angled press line with full reach after convergence.
            let base = Point3(-0.025, start.y, start.z)
            let projection = simd_dot(base, direction)
            let travel = sqrt(projection * projection + armLength * armLength - simd_length_squared(base)) - projection
            let path = simd_mix(start, base + direction * travel, Point3(repeating: progress))
            return anchoredArm(origin, origin + path, pole: [0.82, -0.57, 0], palm: [-1, 0, 0])
        case .press:
            let finish = simd_normalize(Point3(-0.055, -0.155, 1)) * (a + b)
            let start = Point3(0.17, finish.y, 0.15)
            let path = simd_mix(start, finish, Point3(repeating: progress))
            let joint = bend(origin, origin + path, lengths: (a, b), pole: [0.82, -0.57, 0])
            upper = simd_normalize(joint - origin)
            lower = simd_normalize(origin + path - joint)
            palm = simd_normalize(simd_cross(lower, [0, 1, 0]))
        default:
            guard let recipe = movement.recipe else { preconditionFailure("Missing movement recipe") }
            return recipe.arm(self, progress, legs: legs, other: false)
        }
        let bend = origin + upper * a
        return Arm(shoulder: origin, elbow: bend, wrist: bend + lower * b, palm: palm)
    }

    func stance(width: Float, shin: Float, thigh: Float, depth: Float, lean: Float, upright: Float = 4) -> Legs {
        let foot = Point3(width, ankle.y, ankle.z)
        let a = simd_distance(ankle, knee)
        let b = simd_distance(knee, hip)
        let outward: Float = shin == thigh ? 0 : width > 0.25 ? 0.11 : 0.035
        let dx = (hip.x - width) / (a + b) * (1 - depth) + outward * depth
        let y = a * sqrt(1 - dx * dx)
        let shinPitch = (upright + (shin - upright) * depth) * Float.pi / 180
        let joint = foot + Point3(a * dx, y * cos(shinPitch), y * sin(shinPitch))
        let lateral = hip.x - joint.x
        let planar = sqrt(b * b - lateral * lateral)
        let pitch = (upright + (thigh - upright) * depth) * Float.pi / 180
        let pelvis = joint + Point3(lateral, planar * cos(pitch), planar * sin(pitch))
        return Legs(hip: pelvis, knee: joint, ankle: foot,
                    trunk: simd_quatf(angle: lean * depth, axis: [1, 0, 0]))
    }

    private func wristLine(_ movement: Demonstration, _ progress: Float) -> Point3 {
        if movement.hexBar {
            return [0.35, Self.floorWrist + movement.handleRise, 0.01]
        }
        let width: Float = movement == .sumo ? 0.145 : movement == .stiffLeg ? shoulder.x : 0.245
        let z: Float = movement == .stiffLeg ? 0.077 : 0.136
        return [width, Self.floorWrist, z + (0.13 - z) * progress + 0.054 * sin(.pi * progress)]
    }

    private static var floorWrist: Float {
        Demonstration.plateRadius + 0.078
    }

    func pullStance(_ movement: Demonstration, _ progress: Float, gripWidth: Float? = nil) -> Legs {
        let (width, shin, thigh): (Float, Float, Float) = switch movement {
        case .sumo: (0.34, 24, -59)
        case .stiffLeg: (hip.x, -14, -14)
        case .trapLow: (0.14, 15, -61)
        case .trapHigh: (0.14, 12, -52)
        case .trapSquat: (0.14, 34, -82)
        default: (0.135, 16, -64)
        }
        let bottom = stance(width: width, shin: shin, thigh: thigh, depth: 1, lean: 0)
        let offset = wristLine(movement, 0) - bottom.hip
        let trunk = shoulder - hip
        let dx = gripWidth.map { $0 - shoulder.x } ?? (offset.x - trunk.x)
        let span = hypot(offset.y, offset.z)
        let radius = hypot(trunk.y, trunk.z)
        // Solve the trunk pitch at plate contact instead of shortening the arms
        // or moving the floor for different handle heights and stance widths.
        let cosine = (span * span + radius * radius + dx * dx - armLength * armLength) / (2 * span * radius)
        let lean = atan2(offset.z, offset.y) - acos(simd_clamp(cosine, -1, 1)) - atan2(trunk.z, trunk.y)
        // Finish knee extension before the last few degrees of the hinge so
        // the handles never dip as the shoulders settle above the hips.
        let depth = 1 - progress
        let legs = stance(width: width, shin: shin, thigh: thigh, depth: depth * depth, lean: 0, upright: 2)
        return Legs(hip: legs.hip, knee: legs.knee, ankle: legs.ankle,
                    trunk: simd_quatf(angle: lean * depth, axis: [1, 0, 0]))
    }

    private func rackArm(_ movement: Demonstration, origin: Point3, trunk: simd_quatf) -> Arm {
        if movement == .goblet {
            let center = origin + trunk.act(Point3(-shoulder.x, -0.11, 0.30))
            return anchoredArm(origin, center + Point3(0.082, -0.078, 0), pole: [0.25, -1, 0], palm: [-1, 0, 0])
        }
        if movement == .frontSquat {
            let bar = origin + trunk.act(Point3(0.055, 0.052, 0.13))
            return anchoredArm(origin, bar + Point3(0, -0.030, 0.078), pole: [1, -0.13, 1], palm: [0, 1, 0])
        }
        let bar = origin + trunk.act(Point3(0.19, 0.057, -0.064))
        return anchoredArm(origin, bar - Point3(0, 0.078, 0.030), pole: [0.3, -1, -0.45], palm: [0, 0, 1])
    }

    private func rollerGrip(_ movement: Demonstration) -> Float {
        movement == .wheel ? 0.119 : 0.218
    }

    private func rollout(_ movement: Demonstration, _ progress: Float) -> Legs {
        let joint = Point3(hip.x, 0.052, -0.49)
        let foot = joint + Point3(0, sin(0.17), -cos(0.17)) * simd_distance(ankle, knee)
        let reach = rollerGrip(movement) - shoulder.x
        let startHeight = movement.rollerRadius + 0.078 + sqrt(armLength * armLength - reach * reach)
        let thigh = simd_distance(hip, knee)
        let length = hypot(shoulder.y - hip.y, shoulder.z - hip.z)
        let start = acos((startHeight - joint.y - thigh) / length) + atan2(hip.z - shoulder.z, shoulder.y - hip.y)
        let pitch = start + (1.39 - start) * progress
        let angle = 1.34 * progress
        let pelvis = joint + Point3(0, cos(angle), sin(angle)) * thigh
        return Legs(hip: pelvis, knee: joint, ankle: foot,
                    trunk: simd_quatf(angle: pitch, axis: [1, 0, 0]), footPitch: 2.86)
    }

    private func benchArm(_ movement: Demonstration, _ progress: Float, origin: Point3) -> Arm {
        let neutral = movement == .neutralBench || movement == .floorDumbbell
        let narrow = movement == .closeBench
        let width: Float = narrow ? 0.022 : 0.165
        let topWidth: Float = movement.dumbbellBenchPress || movement == .floorDumbbell ? 0.01 : width
        let top = Point3(topWidth, sqrt(armLength * armLength - topWidth * topWidth), 0)
        let bottom = Point3(neutral ? 0.116 : width, movement.inclined ? 0.057 : 0.103, movement.inclined ? 0.117 : 0.137)
        let palm: Point3 = neutral ? [-1, 0, 0] : [0, 0, 1]
        let depth = movement.dumbbellBenchPress ? 1 - progress : progress
        if movement.floorPress {
            // Stop the upper arms on the floor, with wrists stacked over elbows.
            let direction = simd_normalize(Point3(neutral ? 0.45 : 0.74, 0, 1))
            let drop = origin.y - 0.047
            let length = simd_distance(shoulder, elbow)
            let end = direction * sqrt(length * length - drop * drop) + Point3(0, simd_distance(elbow, wrist) - drop, 0)
            let pause = movement == .floorBar ? min(1, depth / 0.985) : depth
            let path = simd_mix(top, end, Point3(repeating: pause))
            return anchoredArm(origin, origin + path, pole: direction, palm: palm)
        }
        let path = simd_mix(top, bottom, Point3(repeating: depth))
        let pole: Point3 = neutral || narrow ? [0.57, -0.75, 1] : [1, -0.75, 0.65]
        return anchoredArm(origin, origin + path, pole: pole, palm: palm)
    }

    func anchoredArm(_ origin: Point3, _ target: Point3, pole: Point3, palm: Point3) -> Arm {
        let a = simd_distance(shoulder, elbow)
        let b = simd_distance(elbow, wrist)
        let joint = bend(origin, target, lengths: (a, b), pole: pole)
        return Arm(shoulder: origin, elbow: joint, wrist: target, palm: palm)
    }
}
