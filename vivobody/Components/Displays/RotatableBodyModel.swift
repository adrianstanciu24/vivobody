//
//  RotatableBodyModel.swift
//  vivobody
//
//  SwiftUI wrapper around the anatomical body model. Hosts a single
//  SceneKit surface (transparent background, so the screen shows
//  through) and adds a horizontal drag-to-rotate gesture that spins
//  only the "bodyPivot" node about its vertical axis.
//
//  Today holds its camera mark. Library idles on a turntable with a slow drift
//  so the hero never reads as a screenshot. How fast it drifts is a
//  user preference (`BodyDriftSpeed`, set in Settings, Low by
//  default); the rest of the tuning lives in the `Drift` enum. The
//  finger always wins: touching stops the drift dead, a flick coasts
//  and bleeds off into the drift speed, and parking the model holds
//  still for a grace period before the drift eases back in. Honors
//  Reduce Motion by never self-moving; verification runs pass
//  `--static-body` for the same stillness (deterministic screenshots
//  and a responsive accessibility bridge on the simulator).
//
//  The pan recogniser is deliberately direction-locked to horizontal:
//  a mostly-vertical drag fails the gesture so the enclosing
//  ScrollView keeps ownership of vertical scrolling. The model is the
//  hero atop the Today screen, which scrolls — the two must coexist.
//

import SceneKit
import SwiftUI

// MARK: - Direction-locked horizontal pan

/// Fails itself the moment a drag reads as mostly-vertical, handing
/// the touch back to the surrounding ScrollView.
final class HorizontalPanGesture: UIPanGestureRecognizer {
    private var directionLocked = false

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
        super.touchesMoved(touches, with: event)
        guard !directionLocked, state == .began || state == .changed else { return }
        let velocity = velocity(in: view)
        directionLocked = true
        if abs(velocity.y) > abs(velocity.x) {
            state = .failed
        }
    }

    override func reset() {
        super.reset()
        directionLocked = false
    }
}

// MARK: - Representable

struct RotatableBodyModel: UIViewRepresentable {
    static let sensitivity: Float = 0.008
    private static let viewTag = 999

    /// How long a re-tint takes to cross-fade in. Development for a
    /// large history resolves after the figure is already on screen,
    /// so the colour blooms into the muscles rather than snapping on.
    /// Slow enough to read as deliberate, short enough that the
    /// figure never looks stale.
    static let tintTransition: TimeInterval = 1.2

    /// Self-motion tuning — the fixed numbers that shape how the
    /// figure moves on its own. The idle speed itself is not here:
    /// it comes from the user's `BodyDriftSpeed` preference.
    enum Drift {
        /// How long the model holds still after the user parks it
        /// before the drift eases back in — releasing must never feel
        /// like the model snatches control back.
        static let resumeDelay: TimeInterval = 3.5

        /// Exponential rate at which angular velocity approaches its
        /// target. Governs both the flick bleed-off and the ease back
        /// up to idle speed; higher = snappier.
        static let approachRate: Float = 2.6

        /// A release slower than this is a park, not a flick.
        static let flickThreshold: Float = 0.35

        /// Flick velocity clamp so a hard fling can't spin the model wild.
        static let maxFlickVelocity: Float = 6

        /// Quadrant detent haptics fire only above this speed — the
        /// felt part of a user's spin, never the ambient drift.
        /// Measured against the current idle speed rather than an
        /// absolute floor, since the fast presets idle well above any
        /// fixed threshold; a coast therefore ticks until it settles
        /// back into the drift, which stays silent at every preset.
        static let hapticMargin: Float = 1.15
    }

    /// Height, in points, the viewport is pinned to via an explicit
    /// constraint. The figure's scale is bound to this drawable
    /// height, so it MUST stay constant for the model to hold a fixed
    /// size. We deliberately do NOT let the viewport track its
    /// SwiftUI container: inside a ScrollView the container's height
    /// flexes (safe-area / large-title collapse), and a SwiftUI
    /// `.frame(height:)` on a representable doesn't reliably pin the
    /// underlying view — both let the figure "zoom" mid-scroll.
    var renderHeight: CGFloat

    /// Per-muscle render channels keyed by BodyModel mesh node name.
    /// The owning surface decides whether intensity means chronic
    /// development or temporary exercise anatomy.
    var channels: [String: MuscleMapChannels] = [:]

    var thermal: ThermalFocus?
    var thermalVisible = true
    var todaySculpture: TodaySculpture?
    var workoutSculpture: WorkoutSculpture?
    var onPick: ((ThermalFocus.Pick?) -> Void)?
    var anatomyZoom: Binding<AnatomyZoom>?

    /// Reports the pivot's live Y rotation (radians) on every change —
    /// drag and coast alike. The specimen stage's degree ticks ride
    /// this so figure and turntable rotate as one piece. Called at
    /// frame rate while the model is in motion; keep the observer
    /// small.
    var onRotation: ((Double) -> Void)? = nil

    /// The user's idle-turntable speed. Read here rather than passed
    /// in so every site that shows the figure picks the preference up
    /// for free.
    @AppStorage(SettingsKey.bodyDriftSpeed)
    private var driftSpeedRaw: String = SettingsDefaults.bodyDriftSpeed

    private var driftSpeed: BodyDriftSpeed {
        BodyDriftSpeed(rawValue: driftSpeedRaw) ?? .low
    }

    /// Verification runs pass `--static-body` to pin the turntable: a
    /// constantly animating SceneKit stage starves the simulator's
    /// accessibility bridge and makes scenario screenshots
    /// nondeterministic. Mirrors the Reduce Motion guards in the
    /// Coordinator, so the flag only ever suppresses self-motion.
    static var isStaticBodyForced: Bool {
        CommandLine.arguments.contains("--static-body")
    }

    func makeUIView(context: Context) -> UIView {
        let interval = GraphicsPerformanceSignposts.begin("RotatableBodyModel.makeUIView")
        defer { GraphicsPerformanceSignposts.end("RotatableBodyModel.makeUIView", interval) }

        let container = UIView()
        container.backgroundColor = .clear
        container.clipsToBounds = false

        let scene: SCNScene?
        if let workoutSculpture {
            scene = workoutSculpture.scene
            context.coordinator.workoutSculpture = workoutSculpture
            container.isUserInteractionEnabled = false
        } else if let todaySculpture {
            scene = todaySculpture.scene
            context.coordinator.todaySculpture = todaySculpture
        } else {
            scene = BodyModelScene.make(channels: channels, thermal: thermal != nil)
        }
        let viewport: UIView
        if thermal != nil {
            let view = ThermalViewport(scene: scene)
            if let todaySculpture, !todaySculpture.didPresent {
                let animate = !context.environment.accessibilityReduceMotion && !Self.isStaticBodyForced
                view.onFirstPresentation = {
                    withAnimation(animate ? .easeOut(duration: 0.18) : nil) {
                        todaySculpture.didPresent = true
                    }
                }
            }
            viewport = view
        } else {
            let scnView = SCNView()
            scnView.allowsCameraControl = false
            scnView.antialiasingMode = .multisampling4X
            scnView.autoenablesDefaultLighting = false
            scnView.scene = scene
            scnView.preferredFramesPerSecond = 30
            scnView.pointOfView = scene?.rootNode.childNodes.first { $0.camera != nil }
            viewport = scnView
        }
        context.coordinator.appliedChannels = channels
        viewport.backgroundColor = .clear
        viewport.translatesAutoresizingMaskIntoConstraints = false
        viewport.tag = Self.viewTag
        container.addSubview(viewport)

        let heightConstraint = viewport.heightAnchor.constraint(equalToConstant: renderHeight)
        context.coordinator.heightConstraint = heightConstraint
        NSLayoutConstraint.activate([
            viewport.centerYAnchor.constraint(equalTo: container.centerYAnchor),
            viewport.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            viewport.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            heightConstraint
        ])

        if workoutSculpture == nil {
            let turn = HorizontalPanGesture(
                target: context.coordinator, action: #selector(Coordinator.handlePan(_:))
            )
            if anatomyZoom != nil {
                turn.maximumNumberOfTouches = 1
                container.isMultipleTouchEnabled = true
                let gesture = AnatomyGesture(target: context.coordinator, action: #selector(Coordinator.handleZoom(_:)))
                container.addGestureRecognizer(gesture)
                context.coordinator.zoomGesture = gesture
            }
            container.addGestureRecognizer(turn)
        }
        context.coordinator.onRotation = onRotation
        context.coordinator.driftSpeed = driftSpeed
        context.coordinator.viewport = viewport
        context.coordinator.pivot = scene?.rootNode.childNode(
            withName: "bodyPivot",
            recursively: true
        )
        if let thermal {
            context.coordinator.onPick = onPick
            if onPick != nil {
                container.addGestureRecognizer(UITapGestureRecognizer(
                    target: context.coordinator, action: #selector(Coordinator.handleTap(_:))
                ))
            }
            updateThermal(thermal, context: context)
        } else {
            context.coordinator.beginIdleDrift()
        }

        return container
    }

    private func updateThermal(_ focus: ThermalFocus, context: Context) {
        context.coordinator.anatomyZoom = anatomyZoom
        var focus = focus
        if let gesture = context.coordinator.zoomGesture {
            gesture.isEnabled = focus.pick == nil
            if gesture.state == .began || gesture.state == .changed {
                focus.pose = gesture.zoom.pose
            }
        }
        let motion = !context.environment.accessibilityReduceMotion && !Self.isStaticBodyForced
        let live = thermalVisible && context.environment.scenePhase == .active
        context.coordinator.frame(focus, channels: channels, animated: motion, visible: live)
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        context.coordinator.heightConstraint?.constant = renderHeight
        context.coordinator.onRotation = onRotation
        context.coordinator.setDriftSpeed(driftSpeed)
        context.coordinator.onPick = onPick
        if let thermal {
            updateThermal(thermal, context: context)
            return
        }

        // Re-tint in place when the development map changes (e.g. a
        // workout was just archived) rather than rebuilding the heavy
        // scene. The fade blooms colour into the muscles.
        if let scnView = uiView.viewWithTag(Self.viewTag) as? SCNView,
           context.coordinator.appliedChannels != channels,
           let scene = scnView.scene
        {
            BodyModelScene.apply(
                channels: channels, to: scene,
                transition: Self.tintTransition
            )
            context.coordinator.appliedChannels = channels
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    static func dismantleUIView(_: UIView, coordinator: Coordinator) {
        coordinator.stopMotion()
    }

    @MainActor
    final class Coordinator: NSObject {
        var heightConstraint: NSLayoutConstraint?
        var appliedChannels: [String: MuscleMapChannels] = [:]
        var onRotation: ((Double) -> Void)?
        var driftSpeed: BodyDriftSpeed = .low
        weak var viewport: UIView?
        weak var pivot: SCNNode?
        var todaySculpture: TodaySculpture?
        var workoutSculpture: WorkoutSculpture?
        var onPick: ((ThermalFocus.Pick?) -> Void)?
        var anatomyZoom: Binding<AnatomyZoom>?
        weak var zoomGesture: AnatomyGesture?
        private var focus: ThermalFocus?
        private var move: ThermalMove?
        private var history: ThermalSculpture.History?
        private var breathing = false

        func frame(_ next: ThermalFocus, channels: [String: MuscleMapChannels], animated: Bool, visible: Bool) {
            guard let view = viewport as? ThermalViewport, let scene = view.renderer.scene,
                  let eye = view.renderer.pointOfView, let pivot else { return }
            let shouldBreathe = workoutSculpture == nil && animated && visible && !next.history && next.pick == nil
                && next.framing.y > 1 && !ProcessInfo.processInfo.isLowPowerModeEnabled
            if breathing != shouldBreathe {
                breathing = shouldBreathe
                ThermalSculpture.breathe(in: scene, enabled: breathing)
                view.setNeedsDisplay()
            }
            defer {
                if breathing || (visible && (move != nil || history?.active == true)) {
                    startMotionLink()
                } else if motionLink != nil {
                    stopMotion()
                }
            }
            let liveHistory = animated && visible && focus != nil && !ProcessInfo.processInfo.isLowPowerModeEnabled
            if !liveHistory, history?.active == true {
                history?.finish()
                view.setNeedsDisplay()
            }
            // SwiftUI can create the scene before the scroll pane is attached.
            // Hold the first mark until visibility is confirmed.
            if next == focus, appliedChannels == channels {
                guard let move else { return }
                if !animated || (!visible && motionLink != nil) || (next.timeline && !liveHistory) {
                    move.apply(1, eye: eye, pivot: pivot)
                    self.move = nil
                    view.setNeedsDisplay()
                }
                return
            }
            // A routine can arrive after the first draw without changing the
            // camera mark. Replace its lighting, not the turn already in flight.
            if todaySculpture != nil, next == focus, animated, move?.opening == true {
                move?.sweeps = ThermalSculpture.transition(in: scene, channels: channels, focus: next,
                                                           workoutPortrait: false, opening: true, duration: 0)
                appliedChannels = channels
                return
            }
            let returning = focus == nil && todaySculpture?.didPresent == true
            let previous = focus ?? workoutSculpture?.lastFocus ?? (returning ? todaySculpture?.lastFocus : nil)
            let opening = !returning && workoutSculpture == nil && focus == nil && next.pick == nil && !next.history && animated
            let reveal = workoutSculpture?.didReveal == false && next.exerciseID == nil
            // A sheet may first propose zero height. Follow layout changes
            // immediately; only travel between distinct workout pages.
            let changesPage = previous != nil && previous?.exerciseID != next.exerciseID
            let animate = next.timeline ? liveHistory : animated && !returning && (opening || visible && (workoutSculpture == nil || changesPage))
            let sweeps: [ThermalSculpture.Sweep]
            if next.timeline {
                if history == nil {
                    history = ThermalSculpture.History(pivot: pivot)
                }
                let isolationChanged = next.pick?.muscle != focus?.pick?.muscle
                if focus == nil || isolationChanged || appliedChannels != channels {
                    let duration = isolationChanged || next.pose.angle != focus?.pose.angle ? 0.36 : 0.14
                    history?.retarget(channels, pick: next.pick, duration: animate ? duration : 0)
                    appliedChannels = channels
                }
                if next == focus {
                    if !animate {
                        move?.apply(1, eye: eye, pivot: pivot)
                        move = nil
                        view.setNeedsDisplay()
                    }
                    return
                }
                sweeps = []
            } else {
                sweeps = ThermalSculpture.transition(in: scene, channels: channels, focus: next,
                                                     workoutPortrait: workoutSculpture != nil && next.exerciseID != nil,
                                                     opening: opening, duration: animate ? 0.38 : 0)
            }
            let path = ThermalMove(eye: eye, pivot: pivot, previous: previous, next: next,
                                   opening: opening, reveal: reveal && animate, sweeps: sweeps)
            workoutSculpture?.lastFocus = next
            todaySculpture?.lastFocus = next
            if reveal {
                workoutSculpture?.didReveal = true
            }
            appliedChannels = channels
            focus = next
            lastQuadrant = nil
            if animate {
                move = path
                path.apply(0, eye: eye, pivot: pivot)
            } else {
                move = nil
                path.apply(1, eye: eye, pivot: pivot)
            }
            view.setNeedsDisplay()
        }

        @objc func handleZoom(_ gesture: AnatomyGesture) {
            guard let anatomyZoom, let view = viewport as? ThermalViewport,
                  let eye = view.renderer.pointOfView else { return }
            switch gesture.state {
            case .began:
                var start = anatomyZoom.wrappedValue
                if move != nil, let field = eye.camera?.fieldOfView {
                    start = AnatomyZoom(position: eye.position, field: field)
                    focus?.pose = start.pose
                    move = nil
                    if history?.active != true {
                        stopMotion()
                    }
                }
                gesture.begin(at: start, in: view)
            case .changed:
                gesture.update(in: view)
                let pose = gesture.zoom.pose
                guard focus?.pose != pose else { return }
                focus?.pose = pose
                SCNTransaction.begin()
                SCNTransaction.disableActions = true
                eye.position = SCNVector3(pose.x, pose.y, Float(ThermalMove.cameraZ))
                eye.camera?.fieldOfView = pose.field
                SCNTransaction.commit()
                view.setNeedsDisplay()
                // Only the chrome needs updating mid-gesture. Don't rebuild
                // the history report or re-tint every mesh for every touch.
                if gesture.zoom.enlarged != anatomyZoom.wrappedValue.enlarged {
                    anatomyZoom.wrappedValue = gesture.zoom
                }
            case .ended, .cancelled:
                anatomyZoom.wrappedValue = gesture.zoom
            default:
                break
            }
        }

        @objc func handleTap(_ gesture: UITapGestureRecognizer) {
            guard let view = viewport as? ThermalViewport else { return }
            guard let hit = view.pick(at: gesture.location(in: view)),
                  let name = hit.node.name,
                  let muscle = Muscle.allCases.first(where: { $0.nodeNames.contains(name) })
            else {
                onPick?(nil)
                return
            }
            let p = hit.worldCoordinates
            onPick?(ThermalFocus.Pick(muscle: muscle, point: SIMD3(p.x, p.y, p.z)))
        }

        private var lastX: CGFloat = 0

        // Self-motion: one display link drives both the flywheel coast
        // and the idle drift. Every frame the angular velocity
        // approaches `targetVelocity` exponentially — a flick starts
        // fast and bleeds off into the drift speed; a resume starts at
        // zero and eases up to it. Same equation, both feels.
        private var motionLink: CADisplayLink?
        private var velocity: Float = 0
        private var targetVelocity: Float = 0
        private var resumeTask: Task<Void, Never>?

        /// Which way the turntable idles — follows the user's last
        /// flick so the drift always continues their gesture.
        private var driftDirection: Float = 1

        /// Which quarter turn the stage last sat in — a detent tick
        /// fires on every crossing so rotation is felt, not just seen.
        private var lastQuadrant: Int?

        @objc func handlePan(_ gesture: UIPanGestureRecognizer) {
            guard let container = gesture.view, let pivot else { return }

            let translation = gesture.translation(in: container)
            switch gesture.state {
            case .began:
                if focus == nil {
                    stopMotion()
                } else {
                    move?.takeControl()
                    report(pivot, withHaptics: false)
                }
                if focus?.pick != nil {
                    onPick?(nil)
                }
            case .ended where focus == nil:
                lastX = 0
                release(
                    flick: Float(gesture.velocity(in: container).x) * RotatableBodyModel.sensitivity
                )
            case .changed, .ended:
                let delta = Float(translation.x - lastX)
                if focus != nil {
                    // The paused viewport won't draw an implicit animation to
                    // completion. Present the exact drag angle, including lift.
                    SCNTransaction.begin()
                    SCNTransaction.disableActions = true
                    pivot.eulerAngles.y += delta * RotatableBodyModel.sensitivity
                    SCNTransaction.commit()
                    viewport?.setNeedsDisplay()
                } else {
                    pivot.eulerAngles.y += delta * RotatableBodyModel.sensitivity
                }
                lastX = gesture.state == .ended ? 0 : translation.x
                report(pivot, withHaptics: true)
            case .cancelled, .failed:
                lastX = 0
                guard focus == nil else { return }
                scheduleDriftResume()
            default:
                break
            }
        }

        // MARK: Self-motion

        /// Start (or seamlessly retarget to) the idle drift from the
        /// current velocity. Safe to call any time the model should be
        /// moving on its own.
        func beginIdleDrift() {
            guard !UIAccessibility.isReduceMotionEnabled, !RotatableBodyModel.isStaticBodyForced else { return }
            targetVelocity = driftSpeed.radiansPerSecond * driftDirection
            startMotionLink()
        }

        /// Adopt a new preference. The new speed is eased into through
        /// the same approach curve as everything else, and only while
        /// the turntable is already the thing moving — changing the
        /// setting must never take the model back from a finger that
        /// is holding it, or cut short a park's grace period.
        func setDriftSpeed(_ speed: BodyDriftSpeed) {
            guard focus == nil, speed != driftSpeed else { return }
            driftSpeed = speed
            guard motionLink != nil else { return }
            beginIdleDrift()
        }

        /// The user let go: a flick coasts into the drift, a park
        /// schedules the drift to ease back in after the grace period.
        private func release(flick: Float) {
            guard !UIAccessibility.isReduceMotionEnabled, !RotatableBodyModel.isStaticBodyForced else { return }
            if abs(flick) > Drift.flickThreshold {
                driftDirection = flick > 0 ? 1 : -1
                velocity = min(max(flick, -Drift.maxFlickVelocity), Drift.maxFlickVelocity)
                beginIdleDrift()
            } else {
                scheduleDriftResume()
            }
        }

        private func scheduleDriftResume() {
            guard !UIAccessibility.isReduceMotionEnabled, !RotatableBodyModel.isStaticBodyForced else { return }
            resumeTask?.cancel()
            resumeTask = Task { [weak self] in
                try? await Task.sleep(for: .seconds(Drift.resumeDelay))
                guard !Task.isCancelled else { return }
                self?.beginIdleDrift()
            }
        }

        private func startMotionLink() {
            guard motionLink == nil else { return }
            let link = CADisplayLink(target: self, selector: #selector(motionTick(_:)))
            // The scene renders at 30fps; driving the pivot faster is
            // wasted work for a link that runs whenever the model idles.
            link.preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: 30, preferred: 30)
            link.add(to: .main, forMode: .common)
            motionLink = link
        }

        @objc private func motionTick(_ link: CADisplayLink) {
            guard let pivot else {
                stopMotion()
                return
            }
            guard let viewport, viewport.window != nil, !viewport.bounds.isEmpty else { return }
            if let view = viewport as? ThermalViewport {
                history?.advance(at: link.targetTimestamp)
                if let eye = view.renderer.pointOfView,
                   move?.advance(at: link.timestamp, eye: eye, pivot: pivot) == true
                {
                    move = nil
                }
                view.setNeedsDisplay()
                if move == nil, !breathing, history?.active != true {
                    stopMotion()
                }
                return
            }
            let dt = Float(link.targetTimestamp - link.timestamp)
            velocity = targetVelocity + (velocity - targetVelocity) * exp(-Drift.approachRate * dt)
            pivot.eulerAngles.y += velocity * dt
            let detentFloor = driftSpeed.radiansPerSecond * Drift.hapticMargin
            report(pivot, withHaptics: abs(velocity) > detentFloor)
        }

        func stopMotion() {
            resumeTask?.cancel()
            resumeTask = nil
            motionLink?.invalidate()
            motionLink = nil
            move = nil
            velocity = 0
        }

        // MARK: Reporting

        private func report(_ pivot: SCNNode, withHaptics: Bool) {
            let angle = Double(pivot.eulerAngles.y)
            onRotation?(angle)
            let quadrant = Int((angle / (.pi / 2)).rounded(.down))
            if withHaptics, let last = lastQuadrant, quadrant != last {
                if focus != nil {
                    Haptics.selection()
                } else {
                    Haptics.tick()
                }
            }
            lastQuadrant = quadrant
        }
    }
}

#Preview("Dark") {
    ZStack {
        Color.black.ignoresSafeArea()
        RotatableBodyModel(renderHeight: 420)
            .frame(height: 420)
    }
    .preferredColorScheme(.dark)
}
