//
//  MovementPower.swift
//  vivobody
//
//  Phase cues use normalized time so coaching stays aligned with changes in playback speed.
//

import Foundation

struct PowerSequence {
    let duration: Double
    let peak: Float
    let beats: [(start: Double, phase: String, text: String)]

    init(_ duration: Double, _ peak: Float, _ beats: [(Double, String, String)]) {
        self.duration = duration
        self.peak = peak
        self.beats = beats
    }

    func cue(at time: Double) -> Demonstration.Cue {
        let beat = beats.last { $0.start <= time } ?? beats[0]
        return (beat.phase, beat.text)
    }
}

extension Demonstration {
    typealias Cue = (phase: String, text: String)

    func powerCue(at time: Double) -> (out: Cue, back: Cue) {
        guard let power else { preconditionFailure("Missing power sequence") }
        let current = power.cue(at: time)
        return (current, current)
    }

    var power: PowerSequence? {
        switch self {
        case .boxJump: .init(5.6, 0.22, [
                (0, "DIP", "Bend slightly, then drive through both feet."),
                (0.29, "LAND", "Land softly, stand tall and hold."),
                (0.69, "RESET", "Step down one foot at a time."),
            ])
        case .splitJerk: .init(5, 0.27, [
                (0, "DIP", "Keep your torso upright and the bar on your shoulders."),
                (0.18, "DRIVE", "Drive straight up through both feet."),
                (0.28, "SPLIT", "Punch up as you split. Keep the rear knee soft."),
                (0.52, "RECOVER", "Step the front foot back, then bring the rear foot in."),
                (0.80, "RESET", "Lower the bar to your shoulders."),
            ])
        case .hangSquatClean: .init(5.6, 0.30, [
                (0, "HANG", "Hinge until the bar is just above your knees."),
                (0.20, "DRIVE", "Extend hard with the bar close to your thighs."),
                (0.31, "CATCH", "Whip your elbows through into a full front squat."),
                (0.44, "STAND", "Drive up with your elbows high."),
                (0.72, "RESET", "Guide the bar back to your thighs."),
            ])
        case .hangSquatSnatch: .init(5.6, 0.30, [
                (0, "HANG", "Take a wide grip and hinge to just above the knees."),
                (0.20, "DRIVE", "Sweep the bar to your hips and extend."),
                (0.31, "CATCH", "Pull under and lock out in a full squat."),
                (0.44, "STAND", "Keep the bar over midfoot as you stand."),
                (0.72, "RESET", "Guide the bar back to your hips."),
            ])
        case .floorCleanPull: .init(4.6, 0.42, [
                (0, "PULL", "Push the floor away with your hands just outside your legs."),
                (0.30, "EXTEND", "Brush the upper thighs and finish tall."),
                (0.42, "SHRUG", "Lift your shoulders with both arms straight."),
                (0.62, "RESET", "Hinge, then bend your knees to set the bar down."),
            ])
        case .snatchPull: .init(4.6, 0.42, [
                (0, "PULL", "Start wide and keep the bar close past the knees."),
                (0.30, "EXTEND", "Bring the bar to the hip crease and drive up."),
                (0.42, "SHRUG", "Shrug tall without bending your elbows."),
                (0.62, "RESET", "Guide the bar close to your legs to the floor."),
            ])
        case .cleanHighPull: .init(4.8, 0.42, [
                (0, "PULL", "Use a clean grip and push through the floor."),
                (0.30, "EXTEND", "Drive through your legs before bending your arms."),
                (0.42, "LIFT", "Lead with high elbows toward the lower chest."),
                (0.54, "RESET", "Straighten your arms, then lower to the floor."),
            ])
        case .snatchHighPull: .init(4.8, 0.42, [
                (0, "PULL", "Use a wide grip and stay over the bar past the knees."),
                (0.30, "EXTEND", "Accelerate from the hip crease to full extension."),
                (0.42, "LIFT", "Drive your elbows up and out. Keep the bar close."),
                (0.54, "RESET", "Let your arms lengthen before returning to the floor."),
            ])
        case .overheadSquat: .init(5, 0.56, [
                (0, "LOWER", "Press up on the bar as you squat between your heels."),
                (0.43, "HOLD", "Stay balanced over midfoot below parallel."),
                (0.55, "STAND", "Drive through both feet with locked elbows."),
            ])
        case .snatchBalance: .init(5.2, 0.26, [
                (0, "DIP", "Rest the bar across your traps and dip straight down."),
                (0.17, "DRIVE", "Drive just enough to lift the bar off your back."),
                (0.26, "CATCH", "Push under to locked arms in a full squat."),
                (0.47, "STAND", "Stand with the bar over midfoot."),
                (0.78, "RESET", "Bend your knees to cushion the bar on your traps."),
            ])
        case .powerCleanJerk: .init(9, 0.17, [
                (0, "PULL", "Drive from the floor and extend fully."),
                (0.18, "CATCH", "Catch above parallel with elbows forward, then stand."),
                (0.45, "JERK", "Dip straight down, drive and split under the bar."),
                (0.65, "RECOVER", "Bring the front foot back, then the rear foot forward."),
                (0.79, "RESET", "Lower to the front rack, then to the floor."),
            ])
        case .cleanJerk: .init(9, 0.17, [
                (0, "CLEAN", "Extend before you pull under the bar."),
                (0.22, "CATCH", "Stand from the full squat and settle."),
                (0.45, "JERK", "Dip, drive and split under locked elbows."),
                (0.63, "RECOVER", "Bring the feet in line under the bar."),
                (0.79, "RESET", "Lower to the rack, then to the floor."),
            ])
        case .cleanPull: .init(4.6, 0.46, [
                (0, "SET", "Lower to mid-thigh and pause with straps tight."),
                (0.37, "PULL", "Extend and shrug with straight elbows."),
                (0.62, "RESET", "Set the bar back on the supports."),
            ])
        case .hangClean: .init(5.7, 0.42, [
                (0, "HANG", "Lower above the knees and hold for one second."),
                (0.35, "DRIVE", "Extend fast before bending your elbows."),
                (0.49, "CATCH", "Catch high with elbows forward, then stand."),
                (0.75, "RESET", "Lower the bar to your hips."),
            ])
        case .powerClean: .init(5, 0.3, [
                (0, "PULL", "Keep the bar close and extend fast."),
                (0.34, "CATCH", "Receive in a quarter squat, then stand."),
                (0.72, "RESET", "Guide the bar down to the floor."),
            ])
        case .squatClean: .init(5, 0.3, [
                (0, "PULL", "Extend fully, then pull under the bar."),
                (0.34, "CATCH", "Receive below parallel and stand tall."),
                (0.72, "RESET", "Lower the bar under control to the floor."),
            ])
        case .speedPull: .init(1.8, 0.31, [
                (0, "PULL", "Drive elbows down fast without kicking."),
                (0.36, "RETURN", "Lower quickly to straight arms and repeat."),
            ])
        case .pushJerk: .init(3.8, 0.32, [
                (0, "DRIVE", "Dip and jump straight up with the bar."),
                (0.36, "CATCH", "Drop under with locked elbows, then stand."),
                (0.72, "RESET", "Return the bar to the front rack."),
            ])
        case .chestPass: .init(3, 0.43, [
                (0, "DROP", "Let your partner drop the ball to your hands."),
                (0.34, "PASS", "Absorb and fire back without sitting up."),
                (0.63, "RESET", "Let your partner catch and reset."),
            ])
        case .landminePower: .init(2.1, 0.26, [
                (0, "PRESS", "Drive the sleeve up with no leg drive."),
                (0.40, "RETURN", "Control the arc back to your shoulder."),
            ])
        case .pogoShuffle: .init(2, 0.15, [
                (0, "SHUFFLE", "Alternate short forefoot contacts."),
                (0.5, "TRAVEL", "Keep moving forward with hands on hips."),
            ])
        case .pogos: .init(2.4, 0.2, [
                (0, "REBOUND", "Bounce quickly off both forefeet."),
                (0.5, "FLIGHT", "Pull your toes up in the air."),
            ])
        case .punchThrow: .init(3.4, 0.34, [
                (0, "LOAD", "Hold the ball by your rear shoulder."),
                (0.23, "PUNCH", "Pivot the rear foot and punch through release."),
                (0.61, "RESET", "Receive the return and rebuild your stance."),
            ])
        case .barPushPress: .init(3.6, 0.34, [
                (0, "DRIVE", "Dip shallowly and drive the bar up."),
                (0.42, "FINISH", "Stand tall without dipping under the bar."),
                (0.70, "LOWER", "Return to the front rack."),
            ])
        case .bellPushPress: .init(3.6, 0.34, [
                (0, "DRIVE", "Use a quick dip to drive both weights up."),
                (0.42, "FINISH", "Straighten both arms without a second dip."),
                (0.70, "LOWER", "Lower both weights to your shoulders."),
            ])
        case .jumpRope: .init(2.8, 0.2, [
                (0, "SKIP", "Keep your elbows close and jump low."),
                (0.5, "REBOUND", "Clear one rope pass per landing."),
            ])
        case .crossThrow: .init(5, 0.45, [
                (0, "CROSS", "Cross over and plant both feet before turning."),
                (0.35, "THROW", "Turn and release at mid-torso height."),
                (0.63, "RESET", "Receive the ball and walk back to the mark."),
            ])
        case .kneelThrow: .init(2.6, 0.31, [
                (0, "LOAD", "Absorb the feed toward your outside hip."),
                (0.22, "THROW", "Turn fast and release with your knee down."),
                (0.6, "RECEIVE", "Catch the return without shifting your base."),
            ])
        case .rotateThrow: .init(3.8, 0.36, [
                (0, "LOAD", "Turn away with the ball by your outside hip."),
                (0.26, "THROW", "Pivot and throw from your hips and trunk."),
                (0.62, "RESET", "Receive the return and reset your stance."),
            ])
        case .skaterJump: .init(2.8, 0.5, [
                (0, "BOUND", "Hop sideways onto the opposite leg."),
                (0.38, "JUMP", "Spring straight up from the receiving leg."),
                (0.68, "LAND", "Land in a split stance and reset."),
            ])
        case .skater: .init(1.7, 0.26, [
                (0, "BOUND", "Push sideways off one foot."),
                (0.54, "LAND", "Land softly on the opposite heel and balance."),
            ])
        case .rotateSlam: .init(4.5, 0.4, [
                (0, "SWEEP", "Circle the ball overhead as you turn."),
                (0.32, "SLAM", "Pivot and release outside the opposite foot."),
                (0.53, "RESET", "Let the ball settle before picking it up."),
            ])
        case .slam: .init(4.5, 0.4, [
                (0, "LIFT", "Reach overhead without leaning back."),
                (0.32, "SLAM", "Drive the ball down and let it go."),
                (0.53, "RESET", "Wait for the ball to settle, then pick it up."),
            ])
        case .hangSnatch: .init(5, 0.3, [
                (0, "HANG", "Lower above your knees with a wide grip."),
                (0.21, "DRIVE", "Extend fast, then pull under."),
                (0.39, "CATCH", "Catch high with straight arms and stand."),
                (0.72, "RESET", "Lower to mid-thigh."),
            ])
        case .powerSnatch: .init(5, 0.3, [
                (0, "PULL", "Drive from the floor with a wide grip."),
                (0.34, "CATCH", "Lock out overhead in a quarter squat."),
                (0.63, "STAND", "Stand, then guide the bar to the floor."),
            ])
        case .squatSnatch: .init(5, 0.3, [
                (0, "PULL", "Keep the bar close through full extension."),
                (0.34, "CATCH", "Lock out overhead below parallel."),
                (0.63, "STAND", "Stand fully, then lower to the floor."),
            ])
        case .landmineDrive: .init(4, 0.4, [
                (0, "SQUAT", "Squat with both hands stacked at your chest."),
                (0.31, "DRIVE", "Drive up and release the lower hand."),
                (0.62, "RESET", "Return with both hands and switch the top hand."),
            ])
        case .thruster: .init(4, 0.4, [
                (0, "SQUAT", "Drop below parallel with elbows forward."),
                (0.30, "DRIVE", "Rise straight into the press without pausing."),
                (0.66, "RESET", "Lower to the rack without another dip."),
            ])
        case .swing: .init(2.1, 0.31, [
                (0, "SNAP", "Drive the hips forward with long arms."),
                (0.42, "FLOAT", "Let the bell float to shoulder height."),
                (0.62, "HIKE", "Hinge as the bell passes between your legs."),
            ])
        default: nil
        }
    }
}
