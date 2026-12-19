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
        case .squat, .pushUp, .romanianDeadlift, .row, .walkingLunge, .pushdown: 1.10
        case .benchPress, .hipThrust: 1.22
        case .lateralRaise: 0.22
        default: 0.68
        }
    }

    @GestureState private var drag = 0.0

    @Binding var showingTechnique: Bool
    @State private var resumeAfterTechnique = false

    var body: some View {
        VStack(spacing: 0) {
            TimelineView(.animation(minimumInterval: 1 / 60, paused: !playing)) { time in
                let stride = (seconds(at: time.date) / 4).truncatingRemainder(dividingBy: 2)
                let phase = stride.truncatingRemainder(dividingBy: 1)
                VStack(spacing: Space.md) {
                    GeometryReader { bounds in
                        MovementViewport(movement: movement, involvement: involvement,
                                         progress: Float(movement == .walkingLunge ? stride : 0.5 - 0.5 * cos(2 * .pi * phase)),
                                         phase: Float(phase), angle: Float(angle + rotation + drag),
                                         aspect: Float(bounds.size.width / max(1, bounds.size.height)))
                    }
                    .accessibilityHidden(true)
                    cue(returning: phase >= 0.5)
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

    private func cue(returning: Bool) -> some View {
        let cues = movement.cues
        return VStack(spacing: Space.xs) {
            Text(returning ? cues.back.phase : cues.out.phase)
                .font(Typography.panelLegend)
                .tracking(Typography.panelLegendTracking)
                .foregroundStyle(Tint.primaryText)
            // Reserve the taller cue's height so the camera never jumps mid-rep.
            ZStack {
                Text(cues.out.text).opacity(returning ? 0 : 1).accessibilityHidden(returning)
                Text(cues.back.text).opacity(returning ? 1 : 0).accessibilityHidden(!returning)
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
    /// Illustrative effort envelopes, not measured EMG. The catalog's role
    /// colors retain the distinction between prime movers and assists.
    func activation(phase: Float) -> Float {
        let peak: Float = switch self {
        case .squat, .pushUp, .romanianDeadlift, .walkingLunge, .benchPress: 0.60
        case .curl, .pullUp, .row, .lateralRaise, .hipThrust, .pushdown: 0.46
        case .press, .overheadPress: 0.38
        }
        let t = phase < peak ? phase / peak : (1 - phase) / (1 - peak)
        return 0.14 + 0.86 * t * t * (3 - 2 * t)
    }

    typealias Cue = (phase: String, text: String)

    var cues: (out: Cue, back: Cue) {
        switch self {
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
    private let muscles: [ThermalSculpture.Sweep]
    private let rig: MovementRig?
    private let movement: Demonstration

    init(_ movement: Demonstration, involvement: Muscle.Involvement) {
        self.movement = movement
        scene = SCNScene()
        let channels = involvement.anatomyNodeChannels.mapValues {
            MuscleMapChannels(intensity: pow($0.intensity, 3))
        }
        rig = MovementRig(scene: scene, channels: channels, movement: movement)
        let focus = ThermalFocus(pose: .full, exerciseID: nil, history: true, pick: nil)
        muscles = ThermalSculpture.transition(in: scene, channels: channels, focus: focus,
                                              workoutPortrait: false, opening: false, duration: 0)
        for sweep in muscles {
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
        case .press: ([0, 0.68, 0.105], 0.79, 0.69, 0.065)
        case .pushUp: ([0, 0.32, -0.08], 0.65, 1.01, 0.28)
        case .pullUp: ([0, 1.20, 0], 1.27, 0.71, 0.035)
        case .row: ([0, 0.74, 0.04], 0.87, 0.65, 0.10)
        case .lateralRaise: ([0, 0.90, 0], 1.04, 0.94, 0.06)
        case .overheadPress: ([0, 1.06, 0], 1.19, 0.61, 0.035)
        case .benchPress: ([0, 0.52, -0.06], 0.86, 1.15, 0.32)
        case .hipThrust: ([0, 0.42, 0], 0.76, 1.01, 0.26)
        case .pushdown: ([0, 1.04, 0.39], 1.24, 0.80, 0.065)
        case .walkingLunge: ([0, 0.86, 0.08], 1.03, 0.86, 0.075)
        case .romanianDeadlift: ([0, 0.89, 0.08], 1.06, max(0.64, 1.02 * abs(cos(angle)) + 0.15 * abs(sin(angle))), 0.065)
        default: ([0, 0.89, 0.025], 1.025, 0.60, 0.035)
        }
        let radius = max(halfHeight, halfWidth / max(0.25, aspect)) / tan(13 * Float.pi / 180)
        // Rebuild from world up on every drag so roll cannot accumulate between frames.
        let yaw = simd_quatf(angle: angle, axis: [0, 1, 0])
        let pitch = simd_quatf(angle: -atan(elevation), axis: [1, 0, 0])
        SCNTransaction.begin()
        SCNTransaction.disableActions = true
        camera.simdOrientation = yaw * pitch
        camera.simdPosition = target + yaw.act(Point3(0, elevation, 1)) * radius
        rig?.pose(movement, progress: progress, grips: equipment.grips)
        equipment.update()
        let level = movement.activation(phase: phase)
        for muscle in muscles {
            muscle.activate(level)
        }
        SCNTransaction.commit()
    }
}
