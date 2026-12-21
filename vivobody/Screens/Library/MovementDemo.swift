//
//  MovementDemo.swift
//  vivobody
//
//  Presents a full-screen exercise loop with phase cues, camera controls and on-demand technique guidance.
//

import SceneKit
import SwiftUI
import VivoKit

struct MovementDemo: View {
    let movement: Demonstration
    let involvement: Muscle.Involvement
    @Environment(\.displayScale) private var displayScale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var playing = false
    @State private var slow = false
    @State private var anchor = Date.now
    @State private var elapsed = 0.0
    @State private var rotation = 0.0
    private var angle: Double {
        switch movement {
        case .trxHighRow, .machineWideRow, .singleMachineWide, .singleCableWide, .machineReverse, .bandReverse,
             .machinePulldown: 2.53
        case .cableReverse: 2.81
        case .trxLowRow, .machineRow, .singleMachineRow, .singleCableRow: 2.05
        case .trxPushUp, .trxTuck, .trxPlank, .trxPike, .trxHamstring, .invertedRow, .trxRollout: 1.29
        case .trxPress, .trxExtension, .trxCurl, .trxSquat, .machinePreacher, .machineTriceps, .machineDip: 1.02
        case .bandFly, .machineFly, .cablePress: 0.41
        case .activeHang, .passiveHang: 2.57
        case .hipAbduction, .hipAdduction: 0.39
        case .legCurl, .singleCurl, .legExtension, .singleExtension, .standingCalf, .singleStandingCalf,
             .singleSeatedCalf, .seatedCalf, .bulgarian, .splitSquat, .forwardLunge, .reverseLunge, .stepUp, .loadedStep: 1.04
        case .highPlank, .lowPlank, .wallSit, .tibialis, .hollow, .straightLeg, .singleBridge, .singleThrust,
             .sledCalf, .legPress, .inclineLegPress: 1.31
        case .bandThrust: 0.91
        case .machineIncline, .machineDecline, .assistedDip: 1.08
        case .assistedPull, .assistedChin: 2.44
        case .smithSquat, .smithRow, .seatedSmith, .barShrug, .preacher, .ezCurl: 0.94
        case .seatedBar: 0.31
        case .shrug: 2.62
        case .declineSmith, .declineBar, .smithBench, .smithIncline: 0.74
        case .declineDumbbell, .skullCrusher, .barPullover, .dumbbellPullover, .overheadExtension,
             .wristCurl, .reverseWrist, .straightPulldown, .cableRow, .hangingLeg, .hangingKnee: 1.23
        case .wideCableRow, .scapular: 2.55
        case .ropeCurl, .uprightRow: 0.96
        case .squat, .pushUp, .romanianDeadlift, .row, .walkingLunge, .pushdown, .handsElevated, .feetElevated,
             .kneePushUp, .frontRaise, .cableCurl, .reverseCableCurl: 1.10
        case .hipThrust, .dumbbellBench, .inclineDumbbell, .neutralBench, .floorDumbbell: 1.22
        case .benchPress, .inclineBench, .closeBench, .floorBar: 0.69
        case .barRow, .underhandRow, .barOverhead, .barCurl, .backSquat, .frontSquat, .goodMorning,
             .wideRow, .deadlift, .stiffLeg, .goblet: 0.93
        case .wheel, .barRollout, .sitUp, .calfRaise, .bridge, .curlUp, .reverseCrunch, .ballSitUp: 1.27
        case .barBridge: 0.76
        case .flatFly: 0.51
        case .supportedRow: 1.97
        case .proneFly, .supportedWideRow: .pi
        case .reverseFly: 0.40
        case .lateralRaise: 0.22
        default: movement.recipe?.camera.angle ?? 0.68
        }
    }

    @GestureState private var drag = 0.0

    @Binding var showingTechnique: Bool
    @State private var resumeAfterTechnique = false

    var body: some View {
        VStack(spacing: 0) {
            TimelineView(.animation(minimumInterval: 1 / 60, paused: !playing)) { time in
                let stride = (seconds(at: time.date) / movement.duration).truncatingRemainder(dividingBy: 2)
                let phase = movement.phase(at: stride.truncatingRemainder(dividingBy: 1))
                VStack(spacing: Space.md) {
                    GeometryReader { bounds in
                        MovementViewport(movement: movement, involvement: involvement,
                                         progress: movement.progress(stride: stride, phase: phase),
                                         phase: Float(phase), angle: Float(angle + rotation + drag),
                                         aspect: Float(bounds.size.width / max(1, bounds.size.height)))
                    }
                    .accessibilityHidden(true)
                    cue(phase: phase, right: stride >= 1)
                }
            }
            controls
                .padding(.vertical, Space.sm)
            Button {
                showingTechnique = true
            } label: {
                HStack(spacing: Space.sm) {
                    Image(systemName: "chevron.up")
                    Text("Technique & common mistakes")
                }
                .font(Typography.sectionHeading)
                .foregroundStyle(Ink.secondary)
                .frame(maxWidth: .infinity, minHeight: Space.tapMin)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("exercise-demo-technique")
            .overlay(alignment: .top) { Surface.edge.frame(height: 0.5) }
            .padding(.horizontal, Space.gutter)
        }
        .background {
            GeometryReader { bounds in
                Rectangle().fill(.white)
                    .colorEffect(ShaderLibrary.graphite(.float2(bounds.size), .float(displayScale)))
                    .overlay(LinearGradient(colors: [.black.opacity(0.65), .clear, .black.opacity(0.5)], startPoint: .top, endPoint: .bottom))
            }
            .background(Color.black)
            .ignoresSafeArea()
        }
        .contentShape(Rectangle())
        .simultaneousGesture(DragGesture(minimumDistance: 12).updating($drag) { value, state, _ in
            let delta = value.translation
            if abs(delta.width) > abs(delta.height) {
                state = Double(delta.width) / 90
            }
        }.onEnded { value in
            let delta = value.translation
            if abs(delta.width) > abs(delta.height) {
                rotation += Double(delta.width) / 90
            } else if delta.height < -48 {
                showingTechnique = true
            }
        })
        .onAppear {
            if !reduceMotion, !CommandLine.arguments.contains("--static-body") {
                setPlaying(true)
            }
        }
        .onDisappear { setPlaying(false) }
        .onChange(of: showingTechnique) { _, visible in
            if visible {
                resumeAfterTechnique = playing
                setPlaying(false)
            } else if resumeAfterTechnique, scenePhase == .active {
                setPlaying(true)
            }
        }
        .onChange(of: reduceMotion) { _, reduced in
            if reduced {
                resumeAfterTechnique = false
                setPlaying(false)
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active {
                resumeAfterTechnique = false
                setPlaying(false)
            }
        }
    }

    private func cue(phase: Double, right: Bool) -> some View {
        let cues = movement.cues(at: phase, right: right)
        let returning = movement == .proneTYW ? (phase * movement.duration).truncatingRemainder(dividingBy: 6) >= 5 : phase >= 0.5
        let holding = (movement.holdsAtPeak && phase == 0.5)
            || (movement.hangingRaise && (phase == 0.5 || phase == 1))
        let resting = phase == 1 && (movement.scapularBand || movement == .singleBar)
        let rest = movement.scapularBand ? "Rest for five seconds." : "Reset with the plates on the floor."
        let side = movement.alternatingReach ? (right ? "RIGHT ARM · " : "LEFT ARM · ") : ""
        return VStack(spacing: Space.xs) {
            Text(side + (resting ? "REST" : holding ? "HOLD" : returning ? cues.back.phase : cues.out.phase))
                .font(Typography.panelLegend)
                .tracking(Typography.panelLegendTracking)
                .foregroundStyle(Tint.primaryText)
            // Reserve the taller cue's height so the camera never jumps mid-rep.
            ZStack {
                Text(cues.out.text).opacity(returning ? 0 : 1).accessibilityHidden(returning)
                Text(cues.back.text).opacity(returning && !holding && !resting ? 1 : 0)
                    .accessibilityHidden(!returning || holding || resting)
                if movement.scapularBand || movement == .singleBar {
                    Text(rest).opacity(resting ? 1 : 0).accessibilityHidden(!resting)
                } else if holding {
                    Text("Hold for one second.")
                }
            }
            .font(Typography.headline)
            .foregroundStyle(Ink.primary)
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, Space.gutter)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("exercise-demo-cue")
    }

    private var controls: some View {
        HStack(spacing: Space.sm) {
            Button {
                setPlaying(!playing)
            } label: {
                Image(systemName: playing ? "pause.fill" : "play.fill")
                    .frame(width: 44, height: 44)
                    .foregroundStyle(Tint.onAccent)
                    .background(Tint.primary, in: Circle())
            }
            .accessibilityLabel(playing ? "Pause demonstration" : "Play demonstration")
            Button {
                resetClock()
                slow.toggle()
            } label: {
                Text(slow ? "0.5×" : "1×")
            }
            .accessibilityLabel("Playback speed")
            .accessibilityValue(slow ? "Half speed" : "Normal speed")
            Spacer()
            Button("Front") { rotation = -angle }
            Button("Side") { rotation = .pi / 2 - angle }
        }
        .font(Typography.metricInline)
        .buttonStyle(DemoControl())
        .padding(.horizontal, Space.gutter)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }

    private func seconds(at date: Date) -> Double {
        elapsed + (playing ? date.timeIntervalSince(anchor) * (slow ? 0.5 : 1) : 0)
    }

    private func resetClock() {
        let now = Date.now
        elapsed = seconds(at: now)
        anchor = now
    }

    private func setPlaying(_ value: Bool) {
        resetClock()
        playing = value
    }
}

private extension Demonstration {
    var scapularBand: Bool {
        self == .bandDepress || self == .bandRetract
    }

    var holdsAtPeak: Bool {
        self == .bridge || self == .legExtension || self == .machinePreacher || self == .pallofPress
            || self == .cuffAdduct || self == .cuffFlex
            || self == .medxBack || self == .insigniaBack || self == .machineBridge
    }

    func progress(stride: Double, phase: Double) -> Float {
        if power != nil {
            let mirror = self == .landmineDrive || self == .skater || self == .skaterJump
            return Float(phase) * (mirror && stride >= 1 ? -1 : 1)
        }
        return switch self {
        case .plankDrag, .plankWalk: Float(stride)
        case .landmineLunge: Float(phase)
        case .farmerCarry, .suitcaseCarry: Float(stride)
        case .proneTYW: Float(phase)
        case .gobletPress: Float(pow(sin(2 * .pi * phase), 2)) * (phase < 0.5 ? 1 : -1)
        case .prisonerReach:
            Float(0.5 - 0.5 * cos(2 * .pi * phase))
        case .kneeWalk, .ankleWalk:
            Float(stride < 1 ? 0.5 - 0.5 * cos(.pi * phase) : 0.5 + 0.5 * cos(.pi * phase))
        case .russianTwist: Float(sin(.pi * phase)) * (stride < 1 ? 1 : -1)
        case .stirPot: Float(phase < 0.5 ? phase * 2 : 2 - phase * 2)
        case .walkingLunge: Float(stride)
        case .stepUp, .loadedStep: Float(phase)
        default:
            if sustained {
                Float.zero
            } else {
                Float(0.5 - 0.5 * cos(2 * .pi * phase)) * (stride >= 1 && alternatingMotion ? -1 : 1)
            }
        }
    }

    var duration: Double {
        switch self {
        case .landmineLunge, .nordic: 6
        case .flywheel: 3
        case .trxClimber, .bicycle: 2.5
        case .farmerCarry, .suitcaseCarry: 0.63
        case .proneTYW: 18
        case .gobletPress, .prisonerReach: 8
        case .russianTwist: 2.5
        case .pallofPress: 5
        case .hipAbduction, .hipAdduction: 2
        case .stepUp: 6
        case .legExtension, .machinePreacher, .insigniaBack, .machineBridge, .cuffAdduct, .cuffFlex: 5
        case .bandDepress, .bandRetract: 9
        case .medxBack: 7
        case .stirPot: 8
        case .ezCurl, .preacher: 3
        case .hangingKnee, .hangingLeg: 6
        case .sitUp, .bridge, .ballSitUp: 5
        case .sumo, .trapLow, .trapHigh: 4.5
        default: power?.duration ?? 4
        }
    }

    func phase(at fraction: Double) -> Double {
        let seconds = fraction * duration
        switch self {
        case .flywheel:
            return seconds < 0.65 ? seconds / 1.3 : 0.5 + (seconds - 0.65) / 4.7
        case .preacher:
            return seconds < 1 ? seconds / 2 : 0.5 + (seconds - 1) / 4
        case .hangingKnee, .hangingLeg:
            return seconds < 2 ? seconds / 4 : min(1, max(0.5, (seconds - 1) / 4))
        case .scapular:
            return seconds < 1.9 ? seconds / 3.8 : max(0.5, (seconds - 0.2) / 3.8)
        case .bandThrust:
            return seconds < 1.2 ? seconds / 2.4 : 0.5 + (seconds - 1.2) / 5.6
        case .medxBack:
            return seconds < 2 ? seconds / 4 : max(0.5, (seconds + 1) / 8)
        case .singleBar:
            return seconds < 0.9 ? seconds / 1.8 : min(1, max(0.5, (seconds - 0.2) / 1.8))
        case .bandDepress, .bandRetract:
            return min(1, seconds / 4)
        case .bridge, .legExtension, .machinePreacher, .insigniaBack, .machineBridge, .cuffAdduct, .cuffFlex, .pallofPress:
            return seconds < 2 ? seconds / 4 : max(0.5, (seconds - 1) / 4)
        case .sitUp:
            return seconds < 2 ? seconds / 4 : 0.5 + (seconds - 2) / 6
        case .sumo:
            return seconds < 1.5 ? seconds / 3 : min(1, 0.5 + (seconds - 1.5) / 4.5)
        case .trapLow, .trapHigh:
            return min(1, seconds / 4)
        default:
            return fraction
        }
    }

    /// Illustrative effort envelopes, not measured EMG. The catalog's role
    /// colors retain the distinction between prime movers and assists.
    func activation(phase: Float) -> Float {
        if let power {
            let time: Float = switch self {
            case .pogos, .pogoShuffle, .jumpRope: (phase * 4).truncatingRemainder(dividingBy: 1)
            default: phase
            }
            let burst = max(0, 1 - abs(time - power.peak) * 4)
            let jerk = self == .cleanJerk || self == .powerCleanJerk ? max(0, 1 - abs(time - 0.56) * 8) : 0
            return 0.31 + 0.69 * max(burst, jerk)
        }
        if sustained || self == .stirPot {
            return 0.90
        }
        if self == .farmerCarry || self == .suitcaseCarry {
            return 0.84
        }
        if self == .proneTYW {
            let reset = max(0, (phase * 18).truncatingRemainder(dividingBy: 6) - 5)
            return 0.90 - 0.63 * sin(.pi * reset)
        }
        if self == .gobletPress || self == .prisonerReach {
            return 0.22 + 0.74 * abs(sin((self == .gobletPress ? 2 : 1) * .pi * phase))
        }
        let peak: Float = switch self {
        case .soloChest, .bellPress, .ipsiHinge, .contraHinge: 0.38
        case .singleBell: 0.60
        case .singleBar: 0.25
        case .landmineSquat, .landmineHinge, .oneSkull, .oneOverhead, .romanChair, .pullThrough, .pikePush: 0.60
        case .oneStanding, .oneBench, .oneKneeling, .oneSeated, .landminePress, .singleLandmine, .kneelingLandmine: 0.38
        case .trxPress, .trxExtension, .trxPushUp, .trxRollout, .trxSquat: 0.59
        case .machineDip, .machineTriceps, .cablePress: 0.38
        case .inclineLegPress, .splitSquat, .bulgarian, .forwardLunge, .reverseLunge: 0.58
        case .stepUp, .loadedStep, .legPress: 0.27
        case .smithSquat, .smithBench, .smithIncline, .skullCrusher, .dip, .ringDip, .assistedDip, .barPullover, .dumbbellPullover: 0.60
        case .machineIncline, .machineDecline, .machineOverhead: 0.38
        case .squat, .pushUp, .romanianDeadlift, .walkingLunge, .benchPress, .closeBench, .inclineBench,
             .floorBar, .floorDumbbell, .handsElevated, .feetElevated, .kneePushUp, .frontSquat, .backSquat,
             .goblet, .goodMorning, .wheel, .barRollout, .flatFly, .ballSitUp: 0.60
        case .deadlift, .stiffLeg, .sumo, .trapLow, .trapHigh, .trapSquat: 0.23
        case .press, .overheadPress, .barOverhead, .dumbbellBench, .neutralBench, .inclineDumbbell: 0.38
        default: 0.46
        }
        let t = phase < peak ? phase / peak : (1 - phase) / (1 - peak)
        return 0.14 + 0.86 * t * t * (3 - 2 * t)
    }

    func cues(at phase: Double, right: Bool) -> (out: Cue, back: Cue) {
        switch self {
        case .nordic:
            (("LOWER", "Lean from the knees for three seconds. Keep hips straight."), ("PULL", "Pull back for three seconds without pushing off your hands."))
        case .copenhagen:
            (("LIFT", "Lift your hips and bring both straight legs together."), ("LOWER", "Lower halfway. Let the lower foot touch without taking weight."))
        case .wallHandstand:
            (("LOWER", "Lower to the sponge with only your feet touching the wall."), ("PRESS", "Press to straight arms without kicking or bending at the waist."))
        case .flywheel:
            (("ROTATE", "Turn the thigh inward quickly. Keep the knee at 90°."), ("RESIST", "Resist the cable on the way back. Keep your pelvis still."))
        case .gluteLever:
            (("EXTEND", "Drive your thigh back with the knee softly bent."), ("RETURN", "Stay against the pad as the thigh comes forward."))
        case .sideLift:
            (("LIFT", "Lift your ribs sideways about 30 degrees."), ("LOWER", "Keep the crossed foot fixed and hips still."))
        case .soloMachinePress:
            (("PRESS", "Press one handle up with your back supported."), ("LOWER", "Control the lever without leaning sideways."))
        case .landmineLunge:
            (("STEP BACK", "Keep the sleeve close as the rear knee lowers."), ("DRIVE UP", "Raise the rear knee to hip height, then reset."))
        case .plankDrag:
            (("REACH", "Reach under your chest to the opposite weight."), ("DRAG", "Slide it across, then replace your palm."))
        case .kneeTouch:
            (("TOUCH", "Bring the opposite knee up to meet your hand."), ("RETURN", "Plant your hand and foot before switching."))
        case .hipDrop:
            ((right ? "RIGHT HIP" : "LEFT HIP", "Turn your feet and lower one hip above the floor."), ("CENTER", "Keep both forearms down as you return."))
        case .plankTurn:
            (("OPEN", "Pivot on your feet and reach toward the ceiling."), ("RETURN", "Lower your hand without dropping your hips."))
        case .plankWalk:
            ((right ? "STEP RIGHT" : "STEP LEFT", "Lead with your foot, then move the opposite hand."), ("FOLLOW", "Move the other hand and foot to restore your plank."))
        case .soloMachinePull:
            (("PULL", "Drive one elbow down with your thighs secured."), ("RETURN", "Reach overhead without leaning or twisting."))
        case .bellRotate:
            (("ROW", "Turn your upper back as you row to your armpit."), ("LOWER", "Untwist and straighten your arm, hips still."))
        case .sideExternal:
            (("ROTATE", "Turn your forearm up, elbow on the towel."), ("LOWER", "Return over your stomach without rolling back."))
        case .singleSled:
            (("LOWER", "Lower one carriage with your pelvis supported."), ("PRESS", "Press through one foot without locking the knee."))
        case .lateralLunge:
            (("STEP OUT", "Sit into the lead hip and keep the other leg long."), ("RETURN", "Push through the lead foot to bring your feet together."))
        case .trxClimber:
            ((right ? "RIGHT KNEE" : "LEFT KNEE", "Drive one knee forward with both palms planted."), ("EXTEND", "Straighten the leg before switching sides."))
        case .bicycle:
            ((right ? "RIGHT SHOULDER" : "LEFT SHOULDER", "Curl toward the opposite knee as the other leg extends."), ("CENTER", "Keep your low back down and both feet raised."))
        case .machineTwist:
            (("TURN RIGHT", "Drive the shoulder pads right with your pelvis still."), ("RETURN", "Turn left under control without moving your feet."))
        case .gobletPress:
            (("SQUAT · STAND", "Keep the weight at your chest until you stand."), ("PRESS · LOWER", "Press overhead without dipping again, then lower."))
        case .prisonerReach:
            (("SIT · REACH", "Sit on the bench, then reach into a wide V."), ("RESET · STAND", "Hands behind your head before you stand."))
        case .trxSingleSquat:
            (("SQUAT", "Keep the free leg straight and off the floor."), ("STAND", "Drive through the planted foot, not the straps."))
        case .landmineRotation:
            (("TURN RIGHT", "Guide the sleeve up and across to the other shoulder."), ("TURN LEFT", "Reverse the arc and let your feet pivot slightly."))
        case .russianTwist:
            ((right ? "TURN RIGHT" : "TURN LEFT", "Turn the ball with your chest, feet planted."), ("CENTER", "Keep your pelvis still as you return."))
        case .bandTwist:
            (("TURN RIGHT", "Turn away from the anchor with straight arms."), ("RETURN", "Keep your hips square as the band shortens."))
        case .pallofPress:
            (("PRESS", "Press straight ahead without turning."), ("RETURN", "Bring the handle back to your chest."))
        case .pallofHold:
            (("HOLD", "Keep your feet together and arms extended."), ("BRACE", "Resist the sideways pull without turning."))
        case .wallPress:
            (("PRESS", "Push both palms into the wall at shoulder height."), ("HOLD", "Stay tall without leaning or bending your elbows."))
        case .sidePlank:
            (("HOLD", "Stack your shoulders over the supporting elbow."), ("BRACE", "Keep your hips lifted and your top foot forward."))
        case .trxSidePlank:
            (("HOLD", "Reach up and keep both toes in the cradles."), ("BRACE", "Stack your hips and keep the straps still."))
        case .proneTYW:
            (phase < 1 / 3 ? ("T · 5 SEC", "Lift straight arms out to the sides.") :
                phase < 2 / 3 ? ("Y · 5 SEC", "Reach wide overhead without shrugging.") :
                ("W · 5 SEC", "Draw your elbows down and back."), ("RESET", "Lower your arms and keep your chin down."))
        case .farmerCarry:
            (("WALK", "Walk tall with both weights by your sides."), ("WALK", "Walk tall with both weights by your sides."))
        case .suitcaseCarry:
            (("WALK", "Keep both shoulders level as you walk."), ("WALK", "Keep both shoulders level as you walk."))
        case .ankleWalk, .kneeWalk:
            ((right ? "STEP RIGHT" : "STEP LEFT", "Step sideways without rising."), ("FOLLOW", "Restore the starting gap under tension."))
        case .soloChest:
            (("PRESS", "Press forward and let your shoulder blade glide."), ("RETURN", "Draw the handle back without turning your torso."))
        case .soloOverhead:
            (("EXTEND", "Straighten your elbow with your upper arm high."), ("RETURN", "Bend to about a right angle without leaning."))
        case .soloLat:
            (("PULL", "Drive your elbow down beside your ribs."), ("RETURN", "Reach overhead without letting the stack drop."))
        case .soloPush:
            (("PRESS", "Keep your palm down and straighten your elbow."), ("RETURN", "Bend to a right angle with your upper arm still."))
        case .soloReverse:
            (("PRESS", "Keep your palm up and extend your elbow."), ("RETURN", "Let the handle rise without turning your wrist."))
        case .soloRaise:
            (("RAISE", "Lift your upper arm sideways to shoulder height."), ("LOWER", "Lower without shrugging or leaning."))
        case .cuffAbduct:
            (("LIFT", "Move the cuffed leg sideways with hips level."), ("LOWER", "Bring the leg back without leaning."))
        case .bandAdduct:
            (("PULL", "Draw the leg inward just behind the stance foot."), ("RETURN", "Move out to the side without swinging back."))
        case .cuffAdduct:
            (("PULL", "Draw the straight leg in front of the stance foot."), ("RETURN", "Ease outward while keeping cable tension."))
        case .cuffExtend:
            (("EXTEND", "Reach the thigh back 15 to 20 degrees."), ("RETURN", "Return to neutral without tipping your pelvis."))
        case .cuffFlex:
            (("LIFT", "Lift the straight leg forward toward hip height."), ("LOWER", "Lower slowly without letting the stack settle."))
        case .bandDepress:
            (("PULL", "Draw your shoulder blade down for two seconds."), ("RETURN", "Ease back up for two seconds with a straight arm."))
        case .bandRetract:
            (("PULL", "Draw your shoulder blade back for two seconds."), ("RETURN", "Ease forward for two seconds without shrugging."))
        case .bandInternal:
            (("ROTATE", "Turn your forearm across your stomach."), ("RETURN", "Keep your elbow still as the band draws you out."))
        case .cableExternal:
            (("ROTATE", "Turn your forearm away from your stomach."), ("RETURN", "Rotate inward without moving your elbow."))
        case .cableInternal:
            (("ROTATE", "Draw the handle across your stomach."), ("RETURN", "Let the forearm turn out with the elbow still."))
        case .singleBar:
            (("STAND", "Stand on one leg with the bar close to your knee."), ("HINGE", "Reach back until the plates touch down."))
        case .singleBell:
            (("HINGE", "Reach the free leg back as the bell passes your knee."), ("STAND", "Drive through your planted foot to stand tall."))
        case .contraHinge:
            (("STAND", "Extend the hip with the weight in the opposite hand."), ("HINGE", "Keep a soft knee and hinge to nearly horizontal."))
        case .ipsiHinge:
            (("STAND", "Extend the hip with the weight on the stance side."), ("HINGE", "Keep your hips square as you hinge forward."))
        case .bellPress:
            (("PRESS", "Press overhead with the bell behind your wrist."), ("LOWER", "Return to the rack without leaning sideways."))
        case .bandAnkle:
            (("LIFT", "Draw the forefoot toward your shin to the stop."), ("LOWER", "Return the sole to the board without twisting."))
        case .hydrant:
            (("LIFT", "Lift one bent knee sideways with your hips level."), ("LOWER", "Bring your knee beneath your hip under control."))
        case .sideAbduct:
            (("LIFT", "Lift the top leg without rolling your hips back."), ("LOWER", "Lower until your legs meet, kneecap forward."))
        case .tableExtend:
            (("LIFT", "Lift the thigh just past your torso with knee bent."), ("LOWER", "Lower without arching or changing the knee angle."))
        case .proneCurl:
            (("CURL", "Bend one knee to about a right angle."), ("LOWER", "Straighten the leg without lifting your hips."))
        case .birdDog:
            (("REACH", "Reach one arm forward and the opposite leg back."), ("RETURN", "Set your hand and knee down before switching."))
        case .deadBug:
            (("REACH", "Extend the opposite arm and leg above the floor."), ("RETURN", "Keep your low back down as you reset."))
        case .plankReach:
            (("REACH", "Reach forward to torso height with hips square."), ("RETURN", "Replace your forearm before switching sides."))
        case .plankTap:
            (("TAP", "Touch the opposite shoulder without twisting."), ("RETURN", "Set your palm under your shoulder, then switch."))
        case .plankRow:
            (("ROW", "Row one weight to your side with hips square."), ("LOWER", "Ground both weights before switching sides."))
        case .landmineRow:
            (("ROW", "Drive your elbows back toward your ribs."), ("LOWER", "Straighten your arms and keep the hinge."))
        case .landminePress:
            (("PRESS", "Press the sleeve up and away with both hands."), ("LOWER", "Bring it back to your chest without leaning."))
        case .landmineSquat:
            (("SQUAT", "Sit down with the sleeve close to your chest."), ("STAND", "Drive through both feet and stand tall."))
        case .singleLandmine:
            (("PRESS", "Press up and forward without twisting."), ("LOWER", "Return the sleeve to your shoulder."))
        case .kneelingLandmine:
            (("PRESS", "Squeeze your rear glute and press along the arc."), ("LOWER", "Keep your hips square as the bar comes down."))
        case .landmineHinge:
            (("HINGE", "Reach the free leg back and keep your hips level."), ("STAND", "Drive through the planted foot to stand tall."))
        case .oneBench:
            (("PRESS", "Press over your chest with both shoulders down."), ("LOWER", "Lower beside your chest without rolling."))
        case .oneStanding:
            (("PRESS", "Press overhead without using your legs."), ("LOWER", "Return to shoulder height with your ribs down."))
        case .oneSeated:
            (("PRESS", "Press straight up without leaning sideways."), ("LOWER", "Lower to your shoulder with both feet planted."))
        case .oneKneeling:
            (("PRESS", "Brace your trunk and reach overhead."), ("LOWER", "Lower to your shoulder without arching."))
        case .oneRaise:
            (("RAISE", "Lead with your elbow up to shoulder height."), ("LOWER", "Lower slowly without swinging your torso."))
        case .oneShrug:
            (("SHRUG", "Lift one shoulder straight toward your ear."), ("LOWER", "Let it descend without rolling forward."))
        case .oneRow:
            (("ROW", "Pull toward your armpit with your torso steady."), ("LOWER", "Reach down without rotating your chest."))
        case .oneCurl:
            (("CURL", "Keep your palm up and elbow by your side."), ("LOWER", "Straighten your arm without swinging."))
        case .concentration:
            (("CURL", "Curl with your upper arm against your thigh."), ("LOWER", "Keep contact as you extend your elbow."))
        case .onePreacher:
            (("CURL", "Keep your upper arm on the pad as you curl."), ("LOWER", "Extend slowly without lifting your shoulder."))
        case .pronation:
            (("ROTATE", "Turn from palm up toward thumb up."), ("RETURN", "Rotate back with your forearm supported."))
        case .supination:
            (("ROTATE", "Turn from palm down toward thumb up."), ("RETURN", "Rotate back without bending your wrist."))
        case .oneSkull:
            (("LOWER", "Bend your elbow beside your head."), ("EXTEND", "Straighten your arm with the upper arm still."))
        case .oneOverhead:
            (("LOWER", "Lower behind your head with your elbow high."), ("EXTEND", "Straighten overhead without arching."))
        case .kickback:
            (("EXTEND", "Straighten your elbow with your upper arm high."), ("RETURN", "Bend your elbow without dropping it."))
        case .insigniaBack:
            (("EXTEND", "Press into the back pad until upright."), ("RETURN", "Ease forward with your feet braced."))
        case .medxBack:
            (("EXTEND", "Uncurl slowly against the pad with hips fixed."), ("RETURN", "Curl forward under control for four seconds."))
        case .romanChair:
            (("HINGE", "Fold at your hips with your spine neutral."), ("EXTEND", "Lift until your torso lines up with your legs."))
        case .machineBridge:
            (("LIFT", "Drive through your feet and squeeze your glutes."), ("LOWER", "Lower your hips with your ribs down."))
        case .machinePullover:
            (("PULL", "Sweep your elbows down toward your sides."), ("RETURN", "Let your elbows rise without lifting your ribs."))
        case .pullThrough:
            (("HINGE", "Push your hips back as the rope passes between your legs."), ("STAND", "Drive your hips forward without leaning back."))
        case .ropeOverhead:
            (("EXTEND", "Straighten your elbows with your upper arms still."), ("RETURN", "Bend your elbows behind your head."))
        case .cableCrunch:
            (("CRUNCH", "Curl your ribs toward your pelvis with hips still."), ("RETURN", "Uncurl slowly without pulling with your arms."))
        case .bandPull:
            (("PULL", "Drive your elbows down until your chin clears the bar."), ("LOWER", "Descend to straight arms without swinging."))
        case .pikePush:
            (("LOWER", "Bend your elbows and keep your hips high."), ("PRESS", "Push the floor away to straighten your arms."))
        case .stirPot:
            (("CIRCLE", "Circle your forearms while keeping your hips still."), ("REVERSE", "Trace the same circle in the opposite direction."))
        case .trxPlank:
            (("HOLD", "Keep your elbows under your shoulders."), ("HOLD", "Brace your glutes and keep the straps still."))
        case .trxSquat:
            (("LOWER", "Sit back with light tension in both straps."), ("STAND", "Drive through your feet, not the handles."))
        case .trxLowRow:
            (("PULL", "Draw your elbows close to your ribs."), ("LOWER", "Extend your arms without bending at the hips."))
        case .trxHighRow:
            (("PULL", "Lead with wide elbows at shoulder height."), ("LOWER", "Keep your body straight as your arms extend."))
        case .trxCurl:
            (("CURL", "Bring your palms toward your temples."), ("LOWER", "Keep both elbows up as your arms straighten."))
        case .trxExtension:
            (("BEND", "Bend your elbows toward a temple-level grip."), ("PRESS", "Straighten your elbows without dropping your arms."))
        case .trxPress:
            (("LOWER", "Lower your chest between the handles."), ("PRESS", "Press away with your whole body in line."))
        case .trxRollout:
            (("REACH", "Reach overhead without arching your back."), ("RETURN", "Draw your arms down with your elbows long."))
        case .trxPushUp:
            (("LOWER", "Lower your chest with both toes in the cradles."), ("PRESS", "Press the floor away without lifting your hips."))
        case .trxTuck:
            (("TUCK", "Draw both knees in with your arms straight."), ("EXTEND", "Return to a plank with your shoulders over your hands."))
        case .trxPike:
            (("PIKE", "Lift your hips with both knees straight."), ("LOWER", "Lower your hips slowly back into line."))
        case .trxHamstring:
            (("CURL", "Draw both heels in with your hips lifted."), ("EXTEND", "Lengthen both legs without dropping your pelvis."))
        case .invertedRow:
            (("PULL", "Bring your chest to the bar with your heels planted."), ("LOWER", "Keep your hips in line as your arms straighten."))
        case .bandFly:
            (("SWEEP", "Bring your hands together at chest height."), ("OPEN", "Keep a soft bend in both elbows."))
        case .bandReverse:
            (("OPEN", "Stretch the band at shoulder height."), ("RETURN", "Keep the same elbow bend as your hands come in."))
        case .cableReverse:
            (("OPEN", "Sweep the crossed cables out with palms down."), ("RETURN", "Cross the handles without bending your elbows."))
        case .machineFly:
            (("SWEEP", "Bring both handles together without pressing."), ("OPEN", "Keep your back supported and elbows soft."))
        case .machineReverse:
            (("OPEN", "Sweep your arms out in line with your shoulders."), ("RETURN", "Keep your chest on the pad and elbows soft."))
        case .cablePress:
            (("PRESS", "Press both handles forward without twisting."), ("RETURN", "Let your elbows pass just behind your ribs."))
        case .machineDip:
            (("PRESS", "Press both handles down with your back supported."), ("RETURN", "Let your arms rise without pushing with your legs."))
        case .machinePreacher:
            (("CURL", "Curl palms up with your upper arms on the pad."), ("LOWER", "Slowly straighten your elbows against the pad."))
        case .machineTriceps:
            (("EXTEND", "Straighten your elbows without lifting your upper arms."), ("RETURN", "Bend your elbows with your feet under the bar."))
        case .latPulldown:
            (("PULL", "Drive your elbows down toward your upper chest."), ("RETURN", "Reach overhead with your thighs under the pad."))
        case .machinePulldown:
            (("PULL", "Drive both elbows down without leaning back."), ("RETURN", "Reach up slowly with your thighs secured."))
        case .machineRow:
            (("ROW", "Draw both elbows toward your lower ribs."), ("RETURN", "Reach forward with your chest against the pad."))
        case .machineWideRow:
            (("ROW", "Pull palms down with both elbows wide."), ("RETURN", "Keep your chest supported as you reach forward."))
        case .singleMachineRow:
            (("ROW", "Pull one elbow toward your lower ribs."), ("RETURN", "Keep the free arm still and your chest supported."))
        case .singleMachineWide:
            (("ROW", "Lead with one elbow at shoulder height."), ("RETURN", "Reach forward without turning off the pad."))
        case .singleCableRow:
            (("ROW", "Draw one elbow toward your hip."), ("RETURN", "Extend the working arm without turning your torso."))
        case .singleCableWide:
            (("ROW", "Drive one elbow out and back at shoulder height."), ("RETURN", "Reach forward while keeping your pelvis square."))
        case .activeHang:
            (("HOLD", "Draw your shoulders away from your ears."), ("HOLD", "Keep your elbows straight and feet clear."))
        case .passiveHang:
            (("HOLD", "Let your shoulders rise toward your ears."), ("HOLD", "Keep your grip closed and your arms straight."))
        case .wallSit:
            (("HOLD", "Keep your thighs level and back against the wall."), ("HOLD", "Keep both feet flat without sliding."))
        case .highPlank:
            (("HOLD", "Stack your shoulders over straight arms."), ("HOLD", "Brace from head to heels and keep breathing."))
        case .lowPlank:
            (("HOLD", "Keep your elbows under your shoulders."), ("HOLD", "Keep your hips in line without sagging."))
        case .hollow:
            (("HOLD", "Press your lower back into the floor."), ("HOLD", "Keep your legs straight and arms by your ears."))
        case .tibialis:
            (("LIFT", "Lift both forefeet while keeping your heels down."), ("LOWER", "Lower your soles without bending your knees."))
        case .standingCalf:
            (("RISE", "Raise both heels into the shoulder pads."), ("LOWER", "Keep your knees straight as your heels descend."))
        case .singleStandingCalf:
            (("RISE", "Push through one forefoot under the pad."), ("LOWER", "Lower the heel with the working knee straight."))
        case .seatedCalf:
            (("RISE", "Lift both heels against the thigh pad."), ("LOWER", "Keep your knees bent and toes relaxed."))
        case .singleSeatedCalf:
            (("RISE", "Raise one heel under the thigh pad."), ("LOWER", "Lower slowly with the working knee bent."))
        case .sledCalf:
            (("PRESS", "Press the edge away with both forefeet."), ("RETURN", "Ease back at the ankles without bending your knees."))
        case .legPress:
            (("PRESS", "Push straight ahead with both feet flat."), ("RETURN", "Bend both knees without lifting your pelvis."))
        case .inclineLegPress:
            (("LOWER", "Lower to a right angle at the knees."), ("PRESS", "Press through both feet without snapping your knees."))
        case .legExtension:
            (("EXTEND", "Straighten both knees together and pause."), ("LOWER", "Bring the pads down without rocking."))
        case .singleExtension:
            (("EXTEND", "Straighten one knee with your back supported."), ("LOWER", "Lower the shin pad without swinging."))
        case .legCurl:
            (("CURL", "Pull both heels down to a right angle."), ("RETURN", "Straighten both knees under control."))
        case .singleCurl:
            (("CURL", "Draw one heel down with your hips secured."), ("RETURN", "Extend the knee without lifting your pelvis."))
        case .hipAbduction:
            (("OPEN", "Press your outer thighs evenly into the pads."), ("RETURN", "Guide your knees together without rocking."))
        case .hipAdduction:
            (("CLOSE", "Squeeze the pads together with your inner thighs."), ("RETURN", "Open evenly without bouncing."))
        case .singleBridge:
            (("LIFT", "Drive through one foot and keep your hips level."), ("LOWER", "Keep the free hip and knee at right angles."))
        case .singleThrust:
            (("LIFT", "Drive through your heel with the toes lifted."), ("LOWER", "Keep your upper back on the bench edge."))
        case .bandThrust:
            (("DRIVE", "Drive your hips up against the band."), ("LOWER", "Resist the band and keep the free leg lifted."))
        case .straightLeg:
            (("RAISE", "Raise one straight leg without tipping your pelvis."), ("LOWER", "Keep your other leg resting on the table."))
        case .splitSquat:
            (("LOWER", "Keep your stance fixed and front thigh level at depth."), ("STAND", "Drive through your front foot without stepping."))
        case .bulgarian:
            (("LOWER", "Rest your rear foot on the bench as you descend."), ("STAND", "Press through the front leg with your heel down."))
        case .forwardLunge:
            (("STEP", "Step forward and lower with your torso tall."), ("RETURN", "Push back through the lead foot to stand together."))
        case .reverseLunge:
            (("STEP", "Step back and stop short of the floor."), ("RETURN", "Drive through the front heel and bring your feet together."))
        case .stepUp:
            (("STEP UP", "Rise through your lead foot and pause on top."), ("STEP DOWN", "Step down with both feet, then reset the lead foot."))
        case .loadedStep:
            (("STEP UP", "Drive through your heel with the weights still."), ("LOWER", "Lower slowly and keep the same foot on the step."))
        case .declineBar:
            (("PRESS", "Press from the lower chest."), ("LOWER", "Return toward your lower chest."))
        case .declineDumbbell:
            (("PRESS", "Press up and slightly inward."), ("LOWER", "Keep your forearms under the weights."))
        case .declineSmith:
            (("PRESS", "Guide the bar up the rails."), ("LOWER", "Keep your legs secured."))
        case .smithBench:
            (("LOWER", "Follow the rails to your lower chest."), ("PRESS", "Keep both shoulders on the bench."))
        case .smithIncline:
            (("LOWER", "Guide the bar to your upper chest."), ("PRESS", "Keep your shoulders supported."))
        case .seatedDumbbell:
            (("PRESS", "Press up with palms forward."), ("LOWER", "Return to shoulder height."))
        case .seatedBar:
            (("PRESS", "Clear your face before pressing overhead."), ("LOWER", "Return to your upper chest."))
        case .seatedSmith:
            (("PRESS", "Press straight up along the rails."), ("LOWER", "Keep your feet planted."))
        case .smithSquat:
            (("LOWER", "Bend until your thighs are parallel."), ("STAND", "Keep your feet under the bar."))
        case .smithRow:
            (("ROW", "Pull along the rails to your lower ribs."), ("LOWER", "Keep your hinge still."))
        case .barPullover:
            (("LOWER", "Reach behind your head with soft elbows."), ("RETURN", "Keep the elbow angle fixed."))
        case .dumbbellPullover:
            (("LOWER", "Lower one dumbbell behind your head."), ("RETURN", "Keep your back against the bench."))
        case .overheadExtension:
            (("EXTEND", "Straighten both elbows above your head."), ("LOWER", "Keep your upper arms still."))
        case .skullCrusher:
            (("LOWER", "Bend the elbows toward your forehead."), ("EXTEND", "Keep your upper arms vertical."))
        case .ezCurl:
            (("CURL", "Curl both angled grips together."), ("LOWER", "Keep your trunk still."))
        case .preacher:
            (("CURL", "Keep both upper arms on the pad."), ("LOWER", "Take two seconds to lower."))
        case .reverseWrist:
            (("LIFT", "Lift the backs of your hands."), ("LOWER", "Keep your palms down."))
        case .wristCurl:
            (("CURL", "Curl both palms upward."), ("LOWER", "Keep your forearms on the bench."))
        case .shrug:
            (("SHRUG", "Lift both shoulders with straight elbows."), ("LOWER", "Hold your split stance."))
        case .barShrug:
            (("SHRUG", "Raise your shoulders straight up."), ("LOWER", "Keep the bar in front of your thighs."))
        case .scapular:
            (("PULL", "Draw your shoulders down and back."), ("RELEASE", "Keep your elbows straight."))
        case .hangingKnee:
            (("RAISE", "Bend your hips and knees to 90 degrees."), ("LOWER", "Straighten both legs without swinging."))
        case .hangingLeg:
            (("RAISE", "Raise both straight legs to hip height."), ("LOWER", "Keep your knees straight."))
        case .dip:
            (("LOWER", "Bend both elbows without swinging."), ("PRESS", "Push down on the bars."))
        case .ringDip:
            (("LOWER", "Keep both rings beside your torso."), ("PRESS", "Straighten your elbows without kicking."))
        case .ropeCurl:
            (("CURL", "Keep your palms facing inward."), ("LOWER", "Keep your arms by your sides."))
        case .uprightRow:
            (("ROW", "Lead with elbows to shoulder height."), ("LOWER", "Avoid shrugging your shoulders."))
        case .straightPulldown:
            (("PULL", "Sweep the bar down to your thighs."), ("RETURN", "Keep the same elbow angle."))
        case .cableRow:
            (("ROW", "Pull the narrow grip to your lower ribs."), ("RETURN", "Keep your torso upright."))
        case .wideCableRow:
            (("ROW", "Pull to your upper chest with wide elbows."), ("RETURN", "Let your shoulder blades move forward."))
        case .machineIncline:
            (("PRESS", "Press up and forward from your upper chest."), ("RETURN", "Lower the handles with your back against the pad."))
        case .machineDecline:
            (("PRESS", "Press down and inward from your lower chest."), ("RETURN", "Guide the handles back without shrugging."))
        case .machineOverhead:
            (("PRESS", "Press overhead without driving through your feet."), ("RETURN", "Lower both handles to shoulder height."))
        case .assistedPull:
            (("PULL", "Palms away, pull your chin above the handles."), ("LOWER", "Ride the pad down to straight elbows."))
        case .assistedChin:
            (("PULL", "Palms facing you, lift your chin past the handles."), ("LOWER", "Straighten your arms without kicking."))
        case .assistedDip:
            (("LOWER", "Bend your elbows with both knees on the pad."), ("PRESS", "Press to straight arms as the pad rises."))
        case .press:
            (("PRESS", "Keep your back against the pad."), ("RETURN", "Bring the handles back slowly."))
        case .curl:
            (("CURL", "Keep your elbows by your sides."), ("LOWER", "Lower both weights together."))
        case .squat:
            (("LOWER", "Keep both feet planted."), ("STAND", "Push through both feet."))
        case .pushUp:
            (("LOWER", "Lower your chest with your body straight."), ("PRESS", "Push the floor away."))
        case .pullUp:
            (("PULL", "Drive your elbows down until your chin clears the bar."), ("LOWER", "Return to a full hang without swinging."))
        case .romanianDeadlift:
            (("HINGE", "Push your hips back and keep the bar close."), ("STAND", "Drive your hips forward to stand tall."))
        case .row:
            (("ROW", "Pull both weights toward your waist."), ("LOWER", "Hold your torso still."))
        case .lateralRaise:
            (("RAISE", "Lift out to shoulder height."), ("LOWER", "Lower both arms without swinging."))
        case .overheadPress:
            (("PRESS", "Press overhead without leaning back."), ("LOWER", "Return both weights to your shoulders."))
        case .benchPress:
            (("LOWER", "Bring the bar to your lower chest."), ("PRESS", "Press up with both feet planted."))
        case .hipThrust:
            (("LIFT", "Drive your hips up to neutral."), ("LOWER", "Keep your upper back anchored."))
        case .pushdown:
            (("EXTEND", "Keep your upper arms still."), ("RETURN", "Bend your elbows under control."))
        case .walkingLunge:
            (("LOWER", "Track your front knee over your foot."), ("STEP", "Drive through your lead foot and step through."))
        case .hammerCurl:
            (("CURL", "Keep your palms facing inward."), ("LOWER", "Straighten both arms together."))
        case .frontRaise:
            (("RAISE", "Lift forward to shoulder height."), ("LOWER", "Keep your torso still."))
        case .chinUp:
            (("PULL", "Keep palms toward you and clear the bar."), ("LOWER", "Return to a full hang."))
        case .handsElevated:
            (("LOWER", "Bring your chest toward the platform."), ("PRESS", "Push the platform away."))
        case .feetElevated:
            (("LOWER", "Keep your feet on the platform."), ("PRESS", "Lift your body as one unit."))
        case .kneePushUp:
            (("LOWER", "Stay straight from knees to shoulders."), ("PRESS", "Push through both hands."))
        case .barCurl, .cableCurl:
            (("CURL", "Keep your palms up and elbows still."), ("LOWER", "Lower the bar under control."))
        case .reverseCableCurl:
            (("CURL", "Keep your palms down and wrists straight."), ("LOWER", "Keep both elbows by your sides."))
        case .barRow:
            (("ROW", "Pull the bar toward your lower ribs."), ("LOWER", "Keep your hinge steady."))
        case .underhandRow:
            (("ROW", "Keep your elbows tucked and palms forward."), ("LOWER", "Hold your torso angle."))
        case .barOverhead:
            (("PRESS", "Clear your face and stack the bar overhead."), ("LOWER", "Return the bar to your upper chest."))
        case .ropePushdown:
            (("EXTEND", "Press the rope down without leaning."), ("RETURN", "Keep your upper arms still."))
        case .closeBench:
            (("LOWER", "Keep your narrow grip as the bar touches your chest."), ("PRESS", "Press without bouncing."))
        case .inclineBench:
            (("LOWER", "Guide the bar to your upper chest."), ("PRESS", "Keep your shoulders against the bench."))
        case .dumbbellBench:
            (("PRESS", "Keep each forearm under its weight."), ("LOWER", "Lower beside your chest."))
        case .neutralBench:
            (("PRESS", "Keep your palms facing each other."), ("LOWER", "Keep your elbows close."))
        case .inclineDumbbell:
            (("PRESS", "Press upward and slightly inward."), ("LOWER", "Return beside your upper chest."))
        case .floorBar, .floorDumbbell:
            (("LOWER", "Let your upper arms touch the floor."), ("PRESS", "Press without bouncing."))
        case .backSquat:
            (("LOWER", "Keep the bar across your upper back."), ("STAND", "Drive through both feet."))
        case .frontSquat:
            (("LOWER", "Keep your elbows high."), ("STAND", "Keep the bar on your shoulders."))
        case .goblet:
            (("LOWER", "Cup the weight at your chest."), ("STAND", "Keep the dumbbell upright."))
        case .goodMorning:
            (("HINGE", "Move your hips back with soft knees."), ("STAND", "Bring your torso upright."))
        case .deadlift:
            (("LIFT", "Straighten hips and knees together."), ("LOWER", "Return the plates to the floor."))
        case .sumo:
            (("LIFT", "Drive up with your arms inside your knees."), ("RESET", "Let the bar settle before lifting."))
        case .stiffLeg:
            (("LIFT", "Extend your hips with straight knees."), ("HINGE", "Lower slowly to the floor."))
        case .trapSquat:
            (("STAND", "Keep your chest up inside the frame."), ("LOWER", "Sit down until the plates touch."))
        case .trapLow:
            (("LIFT", "Drive through both feet with straight arms."), ("RESET", "Set the low handles down under control."))
        case .trapHigh:
            (("LIFT", "Stand tall using the raised handles."), ("RESET", "Return the plates to the platform."))
        case .calfRaise:
            (("RISE", "Lift both heels with straight knees."), ("LOWER", "Keep both forefeet on the step."))
        case .reverseFly:
            (("RAISE", "Sweep your arms out with soft elbows."), ("LOWER", "Keep the same elbow bend."))
        case .wideRow:
            (("ROW", "Lead with wide elbows toward your upper chest."), ("LOWER", "Keep your torso steady."))
        case .wheel, .barRollout:
            (("ROLL OUT", "Reach forward without arching your back."), ("RETURN", "Pull back with your knees planted."))
        case .sitUp:
            (("SIT UP", "Reach toward the ceiling with straight arms."), ("LOWER", "Take three seconds to lie back."))
        case .bridge:
            (("LIFT", "Press through both feet without straightening your knees."), ("LOWER", "Lower your hips over two seconds."))
        case .barBridge:
            (("LIFT", "Raise the padded bar with your hips."), ("LOWER", "Keep your upper back down until the plates touch."))
        case .curlUp:
            (("CURL", "Lift your upper back about 30 degrees."), ("LOWER", "Keep your pelvis still as you uncurl."))
        case .reverseCrunch:
            (("CURL", "Roll your pelvis toward your ribs."), ("LOWER", "Keep your knees bent at 90 degrees."))
        case .ballSitUp:
            (("LOWER", "Hug the ball against your chest."), ("SIT UP", "Keep both legs straight and together."))
        case .flatFly:
            (("OPEN", "Open your arms to shoulder height."), ("SWEEP", "Bring the weights together without pressing."))
        case .proneFly:
            (("RAISE", "Sweep both arms out at shoulder height."), ("LOWER", "Keep the bend in your elbows fixed."))
        case .supportedRow:
            (("ROW", "Pull your elbows toward your waist."), ("LOWER", "Keep your chest against the pad."))
        case .supportedWideRow:
            (("ROW", "Lead with wide elbows and squeeze your shoulder blades."), ("LOWER", "Keep your forearms beneath your elbows."))
        case .inclineCurl:
            (("CURL", "Keep your upper arms behind your torso."), ("LOWER", "Lower both weights with palms up."))
        case .boxJump, .cleanJerk, .cleanPull, .hangClean, .powerClean, .squatClean, .speedPull, .pushJerk,
             .chestPass, .landminePower, .pogoShuffle, .pogos, .punchThrow, .barPushPress, .bellPushPress, .jumpRope,
             .crossThrow, .kneelThrow, .rotateThrow, .skaterJump, .skater, .rotateSlam, .slam, .hangSnatch,
             .powerSnatch, .squatSnatch, .landmineDrive, .thruster, .swing, .splitJerk, .hangSquatClean, .hangSquatSnatch,
             .floorCleanPull, .snatchPull, .overheadSquat, .cleanHighPull, .snatchHighPull, .snatchBalance, .powerCleanJerk:
            powerCue(at: phase)
        }
    }
}

private struct DemoControl: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.horizontal, Space.xs)
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(Rectangle())
            .foregroundStyle(Ink.primary)
            .opacity(configuration.isPressed ? 0.5 : 1)
    }
}

private struct MovementViewport: UIViewRepresentable {
    let movement: Demonstration
    let involvement: Muscle.Involvement
    let progress: Float
    let phase: Float
    let angle: Float
    let aspect: Float

    func makeCoordinator() -> MovementStudio {
        MovementStudio(movement, involvement: involvement)
    }

    func makeUIView(context: Context) -> ThermalViewport {
        let view = ThermalViewport(scene: context.coordinator.scene, playback: true)
        view.backgroundColor = .clear
        view.isUserInteractionEnabled = false
        return view
    }

    func updateUIView(_ view: ThermalViewport, context: Context) {
        context.coordinator.update(progress, phase: phase, angle: angle, aspect: aspect)
        view.setNeedsDisplay()
    }
}

private final class MovementStudio {
    let scene: SCNScene
    private let camera = SCNNode()
    private let equipment: MovementEquipment
    private let muscles: [(sweep: ThermalSculpture.Sweep, side: Float)]
    private let rig: MovementRig?
    private let movement: Demonstration

    init(_ movement: Demonstration, involvement: Muscle.Involvement) {
        self.movement = movement
        scene = SCNScene()
        var channels = involvement.anatomyNodeChannels.mapValues {
            MuscleMapChannels(intensity: pow($0.intensity, 3))
        }
        // The working limb is anatomical left. Keep bilateral stabilizers on the torso.
        var activeSide: [String: Float] = [:]
        if movement.alternatingMotion || movement == .skater || movement == .skaterJump || movement == .pogoShuffle {
            // The progress sign follows the reaching arm, not the opposite moving leg.
            for contribution in involvement.contributions where contribution.role != .stabilizer {
                let group = contribution.muscle.group
                guard group != .core else { continue }
                if movement == .landmineDrive, group == .legs {
                    continue
                }
                if movement == .skater || movement == .skaterJump || movement == .pogoShuffle, group != .legs {
                    continue
                }
                let side: Float = group == .legs && movement != .trxClimber ? -1 : 1
                for name in contribution.muscle.nodeNames {
                    if name.hasSuffix("_L") {
                        activeSide[name] = side
                    }
                    if name.hasSuffix("_R") {
                        activeSide[name] = -side
                    }
                }
            }
        } else if movement.singleWorkingLeg || movement.unilateralArm {
            for contribution in involvement.contributions {
                let group = contribution.muscle.group
                guard movement.unilateralArm ? (group == .chest || group == .arms || group == .back || group == .shoulders) : group == .legs else { continue }
                for name in contribution.muscle.nodeNames where name.hasSuffix("_R") {
                    channels.removeValue(forKey: name)
                }
            }
        }
        rig = MovementRig(scene: scene, channels: channels, movement: movement, activeSide: activeSide)
        var sides: [ObjectIdentifier: Float] = [:]
        if !activeSide.isEmpty {
            scene.rootNode.enumerateChildNodes { node, _ in
                if let name = node.name, let side = activeSide[name], let material = node.geometry?.firstMaterial {
                    sides[ObjectIdentifier(material)] = side
                }
            }
        }
        let focus = ThermalFocus(pose: .full, exerciseID: nil, history: true, pick: nil)
        muscles = ThermalSculpture.transition(in: scene, channels: channels, focus: focus,
                                              workoutPortrait: false, opening: false, duration: 0)
            .map { ($0, sides[ObjectIdentifier($0.material)] ?? 0) }
        for (sweep, _) in muscles {
            sweep.apply(heat: 1, light: 1)
        }
        let root = scene.rootNode
        camera.camera = SCNCamera()
        camera.camera?.fieldOfView = 26
        camera.camera?.projectionDirection = .vertical
        root.addChildNode(camera)
        for (position, intensity) in [(Point3(-2, 4, 3), 1050), (Point3(2, 2, -3), 1150), (Point3(3, 1, 2), 430)] {
            let node = SCNNode()
            node.light = SCNLight()
            node.light?.type = .directional
            node.light?.intensity = CGFloat(intensity)
            node.simdPosition = position
            node.simdLook(at: [0, 0.8, 0])
            root.addChildNode(node)
        }

        equipment = MovementEquipment(movement, in: root)
    }

    func update(_ progress: Float, phase: Float, angle: Float, aspect: Float) {
        let (target, halfHeight, halfWidth, elevation): (Point3, Float, Float, Float) = switch movement {
        case .trxLowRow, .trxHighRow, .trxCurl: ([0, 0.92, -0.08], 1.12, 0.85, 0.09)
        case .trxPress, .trxExtension, .trxRollout: ([0, 0.96, 0.15], 1.13, 0.89, 0.09)
        case .trxSquat: ([0, 0.94, 0.09], 1.12, 0.69, 0.07)
        case .trxPlank, .trxPushUp, .trxPike, .trxTuck: ([0, 0.55, -0.04], 0.74, 1.03, 0.23)
        case .trxHamstring, .invertedRow: ([0, 0.41, 0], 0.68, 1.08, 0.23)
        case .machineFly, .machineReverse: ([0, 0.78, 0.10], 0.95, 0.92, 0.15)
        case .bandReverse: ([0, 0.95, 0.11], 1.10, 0.99, 0.11)
        case .bandFly: ([0, 0.94, -0.16], 1.10, 1.17, 0.14)
        case .cablePress: ([0, 0.94, -0.13], 1.10, 1.04, 0.14)
        case .cableReverse: ([0, 0.94, 0.46], 1.10, 1.22, 0.18)
        case .latPulldown: ([0, 1.00, 0.13], 1.16, 0.82, 0.10)
        case .machinePulldown: ([0, 0.90, 0.13], 1.06, 0.75, 0.10)
        case .machineWideRow, .singleMachineWide: ([0, 0.70, 0.28], 0.86, 0.87, 0.15)
        case .machineRow, .singleMachineRow, .machineDip,
             .machinePreacher, .machineTriceps: ([0, 0.70, 0.19], 0.86, 0.77, 0.15)
        case .singleCableRow, .singleCableWide: ([0, 0.73, 0.12], 0.90, 0.92, 0.15)
        case .activeHang, .passiveHang: ([0, 1.12, 0], 1.18, 0.67, 0.035)
        case .wallSit: ([0, 0.66, 0.20], 0.80, 0.64, 0.10)
        case .highPlank, .lowPlank: ([0, 0.29, 0], 0.56, 1.02, 0.24)
        case .hollow: ([0, 0.33, -0.12], 0.65, 1.14, 0.26)
        case .straightLeg: ([0, 0.72, 0], 0.94, 1.08, 0.21)
        case .singleBridge, .singleThrust, .bandThrust: ([0, 0.48, 0], 0.76, 0.97, 0.24)
        case .standingCalf, .singleStandingCalf: ([0, 0.98, -0.07], 1.13, 0.58, 0.065)
        case .hipAbduction, .hipAdduction: ([0, 0.72, 0.15], 0.86, 0.76, 0.38)
        case .legCurl, .singleCurl, .legExtension, .singleExtension, .seatedCalf, .singleSeatedCalf:
            ([0, 0.73, 0.29], 0.86, 0.76, 0.16)
        case .legPress, .sledCalf: ([0, 0.7, 0.30], 0.87, 1.02, 0.17)
        case .inclineLegPress: ([0, 0.72, 0], 0.91, 1.04, 0.15)
        case .stepUp, .loadedStep: ([0, 1.02, 0.02], 1.21, 0.70, 0.08)
        case .forwardLunge: ([0, 0.88, 0.31], 1.04, 0.7, 0.095)
        case .reverseLunge, .splitSquat: ([0, 0.88, -0.16], 1.04, 0.76, 0.095)
        case .bulgarian: ([0, 0.88, -0.39], 1.04, 0.91, 0.095)
        case .declineBar, .declineSmith, .declineDumbbell: ([0, 0.63, -0.05], 0.96, 1.23, 0.29)
        case .smithBench, .smithIncline: ([0, 0.72, -0.04], 1.03, 1.18, 0.26)
        case .seatedSmith, .seatedBar, .seatedDumbbell, .overheadExtension:
            ([0, 0.85, 0.08], 1.04, movement == .seatedDumbbell || movement == .overheadExtension ? 0.66 : 0.96, 0.10)
        case .barPullover, .dumbbellPullover, .skullCrusher: ([0, 0.56, -0.16], 0.92, 1.22, 0.32)
        case .wristCurl, .reverseWrist: ([0, 0.49, 0.45], 0.84, 0.99, 0.43)
        case .preacher: ([0, 0.66, 0.20], 0.86, 0.96, 0.16)
        case .ezCurl, .barShrug, .smithSquat, .smithRow: ([0, 0.88, 0.07], 1.12, 0.99, 0.12)
        case .dip, .ringDip: ([0, 1.14, 0], 1.27, 0.72, 0.11)
        case .scapular, .hangingKnee, .hangingLeg: ([0, 1.16, movement.hangingRaise ? 0.28 : 0], 1.26, 0.87, 0.06)
        case .ropeCurl, .uprightRow, .straightPulldown: ([0, 1.04, 0.39], 1.24, 0.85, 0.065)
        case .cableRow, .wideCableRow: ([0, 0.76, 0.15], 1.02, 0.99, 0.16)
        case .machineOverhead: ([0, 0.86, 0.105], 0.98, 0.69, 0.065)
        case .machineIncline, .machineDecline, .press: ([0, 0.68, 0.105], 0.79, 0.69, 0.065)
        case .assistedPull, .assistedChin: ([0, 1.17, 0], 1.27, 0.71, 0.035)
        case .assistedDip: ([0, 1.08, 0], 1.20, 0.68, 0.09)
        case .pushUp: ([0, 0.32, -0.08], 0.65, 1.01, 0.28)
        case .pullUp, .chinUp: ([0, 1.20, 0], 1.27, 0.71, 0.035)
        case .kneePushUp: ([0, 0.31, -0.06], 0.68, 0.99, 0.25)
        case .handsElevated, .feetElevated: ([0, 0.44, -0.16], 0.87, 1.09, 0.22)
        case .frontRaise: ([0, 0.91, 0.20], 1.04, 0.70, 0.055)
        case .barRow, .underhandRow: ([0, 0.74, 0.04], 0.91, 1.01, 0.15)
        case .barCurl: ([0, 0.90, 0.10], 1.05, 1.01, 0.065)
        case .barOverhead: ([0, 1.12, 0.035], 1.39, 1.02, 0.035)
        case .row: ([0, 0.74, 0.04], 0.87, 0.65, 0.10)
        case .lateralRaise: ([0, 0.90, 0], 1.04, 0.94, 0.06)
        case .overheadPress: ([0, 1.06, 0], 1.19, 0.61, 0.035)
        case .benchPress, .closeBench: ([0, 0.52, -0.06], 0.86, 1.15, 0.32)
        case .inclineBench: ([0, 0.70, -0.06], 1.03, 1.15, 0.27)
        case .dumbbellBench, .neutralBench, .inclineDumbbell: ([0, 0.61, -0.02], 0.94, 0.94, 0.28)
        case .floorBar, .floorDumbbell: ([0, 0.34, 0.10], 0.75, 1.11, 0.32)
        case .hipThrust: ([0, 0.42, 0], 0.76, 1.01, 0.26)
        case .pushdown, .ropePushdown, .cableCurl, .reverseCableCurl: ([0, 1.04, 0.39], 1.24, 0.85, 0.065)
        case .walkingLunge: ([0, 0.86, 0.08], 1.03, 0.86, 0.075)
        case .romanianDeadlift: ([0, 0.89, 0.08], 1.06, max(0.64, 1.02 * abs(cos(angle)) + 0.15 * abs(sin(angle))), 0.065)
        case .backSquat, .frontSquat, .goodMorning, .sumo, .deadlift, .stiffLeg, .trapLow, .trapHigh, .trapSquat:
            ([0, 0.88, 0], 1.08, max(0.72, 1.01 * abs(cos(angle)) + 0.30 * abs(sin(angle))), 0.11)
        case .wideRow, .reverseFly: ([0, 0.68, 0.12], 0.89, 1.04, 0.24)
        case .wheel, .barRollout: ([0, 0.50, 0.01], 0.92, 1.21, 0.23)
        case .sitUp: ([0, 0.65, 0], 0.88, 1.05, 0.16)
        case .bridge, .curlUp, .reverseCrunch: ([0, 0.33, -0.04], 0.69, 0.99, 0.31)
        case .barBridge: ([0, 0.30, 0], 0.70, 1.10, 0.48)
        case .ballSitUp: ([0, 0.47, -0.02], 0.72, 1.02, 0.24)
        case .flatFly: ([0, 0.62, 0], 0.95, 1.14, 0.49)
        case .proneFly, .supportedWideRow: ([0, 0.64, -0.08], 0.96, 1.01, 0.70)
        case .supportedRow: ([0, 0.64, -0.08], 0.89, 0.92, 0.24)
        case .inclineCurl: ([0, 0.60, 0], 0.83, 0.82, 0.18)
        case .calfRaise: ([0, 0.97, 0.04], 1.12, 0.56, 0.055)
        default: movement.recipe.map { recipe in
                let frame = recipe.camera
                return (frame.target, frame.height, frame.width, frame.elevation)
            } ?? ([0, 0.89, 0.025], 1.025, 0.60, 0.035)
        }
        let radius = max(halfHeight, halfWidth / max(0.25, aspect)) / tan(13 * Float.pi / 180)
        // Rebuild from world up on every drag so roll cannot accumulate between frames.
        let yaw = simd_quatf(angle: angle, axis: [0, 1, 0])
        let pitch = simd_quatf(angle: -atan(elevation), axis: [1, 0, 0])
        SCNTransaction.begin()
        SCNTransaction.disableActions = true
        camera.simdOrientation = yaw * pitch
        camera.simdPosition = target + yaw.act(Point3(0, elevation, 1)) * radius
        rig?.pose(movement, progress: progress, equipment: equipment)
        let level = movement.activation(phase: phase)
        let working: Float = switch movement {
        case .plankDrag: progress < 1 ? 1 : -1
        case .skater, .skaterJump: abs(progress) < 0.35 ? progress : -progress
        case .pogoShuffle: (progress * 4).truncatingRemainder(dividingBy: 1) < 0.5 ? -1 : 1
        default: progress
        }
        for (muscle, side) in muscles {
            muscle.activate(working * side < 0 ? 0.14 : level)
        }
        SCNTransaction.commit()
    }
}

#if DEBUG
    @MainActor
    extension MovementDemo {
        /// Renders the demonstration from its opening camera at one moment of
        /// the first rep, so baked Library thumbnails show the same figure,
        /// equipment and heat as playback.
        static func still(_ movement: Demonstration, involvement: Muscle.Involvement,
                          fraction: Double, turn: Double, pixels: CGFloat) -> UIImage
        {
            let opening = MovementDemo(movement: movement, involvement: involvement,
                                       showingTechnique: .constant(false)).angle
            let phase = movement.phase(at: fraction)
            let studio = MovementStudio(movement, involvement: involvement)
            studio.update(movement.progress(stride: fraction, phase: phase), phase: Float(phase),
                          angle: Float(opening + turn), aspect: 1)
            studio.scene.background.contents = UIColor.clear
            let renderer = SCNRenderer(device: MTLCreateSystemDefaultDevice(), options: nil)
            renderer.autoenablesDefaultLighting = false
            renderer.scene = studio.scene
            renderer.pointOfView = studio.scene.rootNode.childNodes.first { $0.camera != nil }
            return renderer.snapshot(atTime: 1, with: CGSize(width: pixels, height: pixels),
                                     antialiasingMode: .multisampling4X)
        }
    }
#endif
