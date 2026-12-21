//
//  MovementRecipe.swift
//  vivobody
//
//  Maps each supported movement to its joint paths, camera and equipment constraints.
//

import SceneKit

typealias MovementDrive = (MovementJoints.Legs, MovementJoints.Arm, Float) -> Void

protocol MovementRecipe {
    var camera: (target: Point3, height: Float, width: Float, elevation: Float, angle: Double) { get }
    func legs(_ j: MovementJoints, _ t: Float, other: Bool) -> MovementJoints.Legs
    func arm(_ j: MovementJoints, _ t: Float, legs: MovementJoints.Legs, other: Bool) -> MovementJoints.Arm
    func install(_ root: SCNNode, grips: [SCNNode]) -> MovementDrive
    func openHand(other: Bool) -> Bool
    func fingers(_ forearm: Point3, other: Bool) -> Point3
}

extension MovementRecipe {
    func install(_: SCNNode, grips _: [SCNNode]) -> MovementDrive {
        { _, _, _ in }
    }

    func openHand(other _: Bool) -> Bool {
        false
    }

    func fingers(_ forearm: Point3, other _: Bool) -> Point3 {
        forearm
    }
}

extension Demonstration {
    var unilateralArm: Bool {
        self == .landminePower || self == .punchThrow ||
            self == .soloMachinePress || self == .soloMachinePull || self == .sideExternal || self == .bellRotate ||
            singleArmRow || self == .singleLandmine || self == .kneelingLandmine || self == .suitcaseCarry
            || self == .bellPress || recipe is MovementCableSolo || recipe is MovementBandShoulder
            || recipe is MovementDumbbellArms || recipe is MovementDumbbellPress
    }

    var alternatingReach: Bool {
        recipe is MovementCoreReach || self == .plankDrag || self == .kneeTouch || self == .plankTurn || self == .landmineDrive
    }

    var alternatingMotion: Bool {
        alternatingReach || self == .hipDrop || self == .trxClimber || self == .bicycle
    }

    var recipe: (any MovementRecipe)? {
        switch self {
        case .nordic: MovementNordic()
        case .copenhagen: MovementCopenhagen()
        case .wallHandstand: MovementWallHandstand()
        case .flywheel: MovementFlywheel()
        case .cleanJerk, .cleanPull, .hangClean, .powerClean, .squatClean, .pushJerk, .hangSnatch, .powerSnatch,
             .squatSnatch, .barPushPress, .bellPushPress, .thruster, .splitJerk, .hangSquatClean, .hangSquatSnatch,
             .floorCleanPull, .snatchPull, .overheadSquat, .cleanHighPull, .snatchHighPull, .snatchBalance, .powerCleanJerk:
            MovementOlympic(movement: self)
        case .boxJump, .jumpRope, .pogos, .pogoShuffle, .skater, .skaterJump:
            MovementJump(movement: self)
        case .crossThrow, .kneelThrow, .rotateThrow, .punchThrow, .slam, .rotateSlam:
            MovementThrow(movement: self)
        case .chestPass:
            MovementPass()
        case .speedPull, .swing:
            MovementBallistic(movement: self)
        case .landminePower, .landmineDrive:
            MovementLandmine(movement: self)
        case .plankDrag, .kneeTouch, .hipDrop, .plankTurn, .plankWalk, .trxClimber:
            MovementPlankTravel(movement: self)
        case .bicycle, .sideLift, .sideExternal:
            MovementFloorRotation(movement: self)
        case .gluteLever, .soloMachinePress, .soloMachinePull, .machineTwist, .singleSled:
            MovementIndependentStation(movement: self)
        case .bellRotate, .lateralLunge:
            MovementStandingShift(movement: self)
        case .landmineLunge:
            MovementLandmine(movement: self)
        case .gobletPress, .prisonerReach, .trxSingleSquat:
            MovementSquatSequence(movement: self)
        case .landmineRotation, .russianTwist, .bandTwist, .pallofPress, .pallofHold, .wallPress:
            MovementRotation(movement: self)
        case .sidePlank, .trxSidePlank, .proneTYW:
            MovementFloorHold(movement: self)
        case .farmerCarry, .suitcaseCarry, .kneeWalk, .ankleWalk:
            MovementWalk(movement: self)
        case .soloChest, .soloOverhead, .soloLat, .soloPush, .soloReverse, .soloRaise:
            MovementCableSolo(movement: self)
        case .cuffAbduct, .bandAdduct, .cuffAdduct, .cuffExtend, .cuffFlex:
            MovementCuff(movement: self)
        case .bandDepress, .bandRetract, .bandInternal, .cableExternal, .cableInternal:
            MovementBandShoulder(movement: self)
        case .singleBar, .singleBell, .contraHinge, .ipsiHinge, .bellPress:
            MovementSingleHinge(movement: self)
        case .bandAnkle, .hydrant, .sideAbduct, .tableExtend, .proneCurl:
            MovementGroundHip(movement: self)
        case .birdDog, .deadBug, .plankReach, .plankTap, .plankRow:
            MovementCoreReach(movement: self)
        case .landmineRow, .landminePress, .landmineSquat, .singleLandmine, .kneelingLandmine, .landmineHinge:
            MovementLandmine(movement: self)
        case .oneBench, .oneStanding, .oneSeated, .oneKneeling, .oneRaise, .oneShrug, .oneRow:
            MovementDumbbellPress(movement: self)
        case .oneCurl, .concentration, .onePreacher, .pronation, .supination, .oneSkull, .oneOverhead, .kickback:
            MovementDumbbellArms(movement: self)
        case .insigniaBack, .medxBack, .romanChair, .machineBridge, .machinePullover:
            MovementTrunkStation(movement: self)
        case .pullThrough, .ropeOverhead, .cableCrunch, .bandPull, .pikePush, .stirPot:
            MovementRopeWork(movement: self)
        default: nil
        }
    }
}
