//
//  ThermalMove.swift
//  vivobody
//
//  A single, interruptible move for the thermal camera and fiber fronts.
//  Time starts on the first drawable frame, not during archive loading.
//

import SceneKit

@MainActor
struct ThermalMove {
    nonisolated static let cameraZ: CGFloat = 3.70
    private var lastFrame: CFTimeInterval?
    private var elapsed: TimeInterval = 0
    private let origin: SCNVector3
    private let destination: SCNVector3
    private let initialField: CGFloat
    private let finalField: CGFloat
    private let initialAngle: Float
    private let turn: Float
    private let clearance: CGFloat
    private let duration: TimeInterval
    let opening: Bool
    var sweeps: [ThermalSculpture.Sweep]
    private let timeline: Bool
    private var manual = false

    init(eye: SCNNode, pivot: SCNNode, previous: ThermalFocus?, next: ThermalFocus,
         opening: Bool, reveal: Bool, sweeps: [ThermalSculpture.Sweep])
    {
        self.opening = opening
        timeline = next.timeline
        self.sweeps = sweeps
        // The leg shot's top fade is already present during the opening.
        // Keep the crown below it until the camera starts traveling down.
        if opening {
            origin = SCNVector3(0, next.cropped ? 1.58 : 1.50, Float(Self.cameraZ))
            initialField = next.cropped ? 11.9 : 9.7
        } else {
            origin = eye.position
            initialField = eye.camera?.fieldOfView ?? 36
        }
        initialAngle = opening ? -3 * .pi / 4 : pivot.eulerAngles.y
        if next.timeline, let pick = next.pick, let point = pick.point {
            let field: CGFloat = switch pick.muscle.group {
            case .legs, .back: 9.6
            case .arms, .shoulders: 6.7
            default: 7.6
            }
            // Leave the lower third for the readout. Account for the depth
            // of the hit so the marker lands on the same fiber at every yaw.
            let span = 2 * (Float(Self.cameraZ) - point.z) * tan(Float(field) * .pi / 360)
            destination = SCNVector3(point.x, point.y - span * Float(0.5 - ThermalFocus.Pick.inspectionY), Float(Self.cameraZ))
            finalField = field
        } else if let point = next.pick?.point {
            destination = SCNVector3(point.x, point.y, Float(Self.cameraZ))
            finalField = 8.5
        } else {
            destination = SCNVector3(next.framing.x, next.framing.y, Float(Self.cameraZ))
            finalField = next.framing.field
        }
        let reframe = previous?.pose != next.pose || previous?.exerciseID != next.exerciseID
        manual = next.timeline && previous?.pose.angle == next.pose.angle
        let shortest = (next.pose.angle - initialAngle).remainder(dividingBy: 2 * .pi)
        // On the first completed receipt, show both sides before settling.
        // Exercise changes always take the short way around.
        if reveal {
            turn = shortest >= 0 ? shortest - 2 * .pi : shortest + 2 * .pi
        } else {
            turn = reframe ? shortest : 0
        }
        let distance = min(1, max(abs(turn) / .pi, abs(destination.y - origin.y)))
        clearance = opening || next.timeline ? 0 : (reveal ? 7 : 4.5) * CGFloat(distance)
        if next.timeline {
            duration = previous?.pose.angle != next.pose.angle ? 0.56 : next.pick != previous?.pick ? 0.48 : 0.34
        } else {
            duration = opening ? 2.95 : reveal ? 2.4 : next.pick != nil ? 0.44 : 0.58 + 0.36 * Double(distance)
        }
    }

    mutating func takeControl() {
        manual = true
    }

    mutating func advance(at time: CFTimeInterval, eye: SCNNode, pivot: SCNNode) -> Bool {
        // A cold Metal pipeline can stall the first frame. Don't skip the
        // silhouette to catch up, but keep interactive moves on wall time.
        let delta = max(0, time - (lastFrame ?? time))
        lastFrame = time
        elapsed += opening ? min(delta, 1.0 / 15) : delta
        let fraction = min(1, elapsed / duration)
        apply(fraction, eye: eye, pivot: pivot)
        return fraction >= 1
    }

    func apply(_ fraction: Double, eye: SCNNode, pivot: SCNNode) {
        let ease = smoothstep(fraction, from: 0, to: opening ? 0.94 : 1)
        var field = initialField + CGFloat(ease) * (finalField - initialField)
        var t = Float(ease)
        if timeline, initialField != finalField, fraction > 0, fraction < 1 {
            // Constant ratios of magnification feel even at both ends of a
            // long zoom. Couple the pan to the changing visible world span.
            let start = tan(initialField * .pi / 360)
            let end = tan(finalField * .pi / 360)
            let span = start * pow(end / start, CGFloat(ease))
            field = atan(span) * 360 / .pi
            if abs(end - start) > 0.00001 {
                t = Float((span - start) / (end - start))
            }
        }
        let light = opening ? smoothstep(fraction, from: 0.20, to: 0.80) : ease
        let heat = opening ? max(0, (fraction - 0.50) * 2) : fraction
        SCNTransaction.begin()
        SCNTransaction.disableActions = true
        eye.position = SCNVector3(
            origin.x + t * (destination.x - origin.x),
            origin.y + t * (destination.y - origin.y),
            origin.z + t * (destination.z - origin.z)
        )
        eye.camera?.fieldOfView = field + clearance * CGFloat(4 * ease * (1 - ease))
        if !manual {
            // Give the opening turn initial velocity while the camera eases in.
            let rotation = opening ? fraction * (1 + fraction * (1 - fraction)) : ease
            pivot.eulerAngles.y = initialAngle + Float(rotation) * turn
        }
        for sweep in sweeps {
            sweep.apply(heat: Float(heat), light: Float(light))
        }
        SCNTransaction.commit()
    }

    private func smoothstep(_ fraction: Double, from start: Double, to end: Double) -> Double {
        let t = min(1, max(0, (fraction - start) / (end - start)))
        return t * t * (3 - 2 * t)
    }
}
