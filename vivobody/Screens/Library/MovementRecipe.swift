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
    func install(_ root: SCNNode, grips: [SCNNode]) -> MovementDrive { { _, _, _ in } }
    func openHand(other: Bool) -> Bool { false }
    func fingers(_ forearm: Point3, other: Bool) -> Point3 { forearm }
}

extension Demonstration {
    var unilateralArm: Bool {
        singleArmRow || self == .singleLandmine || self == .kneelingLandmine
            || self == .bellPress || recipe is MovementCableSolo || recipe is MovementBandShoulder
            || recipe is MovementDumbbellArms || recipe is MovementDumbbellPress
    }

    var alternatingReach: Bool {
        recipe is MovementCoreReach
    }

    var recipe: (any MovementRecipe)? {
        switch self {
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
