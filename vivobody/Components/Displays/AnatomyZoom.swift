//
//  AnatomyZoom.swift
//  vivobody
//
//  Browsing the training map moves the real camera so taps continue
//  to resolve against the visible mesh, even away from the center.
//

import SceneKit
import UIKit

struct AnatomyZoom: Equatable {
    private static let overview = ThermalFocus.Pose(angle: -0.42, y: 0.9, field: 30.6)
    private static let tangent = tan(overview.field * .pi / 360)

    private(set) var scale: CGFloat = 1
    private var center = CGPoint(x: 0, y: CGFloat(overview.y))

    init() {}

    static var portrait: Self {
        let pose = ThermalFocus.Pose.portrait
        return Self(position: SCNVector3(pose.x, pose.y, 0), field: pose.field)
    }

    init(position: SCNVector3, field: CGFloat) {
        scale = min(4, max(1, Self.tangent / tan(field * .pi / 360)))
        center = CGPoint(x: CGFloat(position.x), y: CGFloat(position.y))
        constrain()
    }

    var enlarged: Bool {
        scale > 1
    }

    var pose: ThermalFocus.Pose {
        guard enlarged else { return Self.overview }
        return .init(angle: Self.overview.angle, y: Float(center.y),
                     field: atan(Self.tangent / scale) * 360 / .pi, x: Float(center.x))
    }

    mutating func magnify() {
        if !enlarged {
            center.y = 1.25
        }
        scale = min(4, scale * 2)
    }

    mutating func move(x: CGFloat, y: CGFloat) {
        let span = 2 * ThermalMove.cameraZ * Self.tangent / scale
        center.x += x * span
        center.y += y * span
        constrain()
    }

    func reframed(from start: CGPoint, to end: CGPoint, factor: CGFloat, depth: CGFloat, in bounds: CGRect) -> Self {
        var result = self
        result.scale = min(4, max(1, scale * factor))
        guard result.enlarged else { return Self() }
        // At the touched depth, keep the point under the original midpoint
        // under the moving midpoint. UIKit's Y increases down the screen.
        let unit = 2 * (ThermalMove.cameraZ - depth) * Self.tangent / bounds.height
        result.center.x += unit * ((start.x - bounds.midX) / scale - (end.x - bounds.midX) / result.scale)
        result.center.y -= unit * ((start.y - bounds.midY) / scale - (end.y - bounds.midY) / result.scale)
        result.constrain()
        return result
    }

    private mutating func constrain() {
        let travel = 1 - 1 / scale
        // Allow more lateral travel around the outstretched arms than at the feet.
        let horizontal = min(travel, max(0.19, 0.40 - 0.55 * abs(center.y - 1.15)))
        let vertical = min(0.84, 1.12 * travel)
        let mid = CGFloat(Self.overview.y)
        center.x = min(horizontal, max(-horizontal, center.x))
        center.y = min(mid + vertical, max(mid - vertical, center.y))
    }
}

/// Claim two touches before an enclosing scroll view starts moving. Measuring
/// both in one gesture avoids counting a pinch's translation twice.
final class AnatomyGesture: UIGestureRecognizer {
    private var fingers: Set<UITouch> = []
    private var start = CGPoint.zero
    private var spread: CGFloat = 0
    private var depth: CGFloat = 0
    private var initial = AnatomyZoom()
    private(set) var zoom = AnatomyZoom()

    override func touchesBegan(_ touches: Set<UITouch>, with _: UIEvent) {
        fingers.formUnion(touches)
        if fingers.count == 2 {
            state = .began
        } else if fingers.count > 2 {
            state = state == .possible ? .failed : .cancelled
        }
    }

    func begin(at zoom: AnatomyZoom, in view: ThermalViewport) {
        initial = zoom
        self.zoom = zoom
        (start, spread) = measure(in: view)
        depth = CGFloat(view.pick(at: start)?.worldCoordinates.z ?? 0)
    }

    func update(in view: ThermalViewport) {
        guard spread > 0, !view.bounds.isEmpty else { return }
        let (point, distance) = measure(in: view)
        zoom = initial.reframed(from: start, to: point, factor: distance / spread, depth: depth, in: view.bounds)
    }

    private func measure(in view: UIView) -> (CGPoint, CGFloat) {
        guard let a = fingers.first?.location(in: view),
              let b = fingers.dropFirst().first?.location(in: view) else { return (.zero, 0) }
        return (CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2), hypot(a.x - b.x, a.y - b.y))
    }

    override func touchesMoved(_: Set<UITouch>, with _: UIEvent) {
        if fingers.count == 2 {
            state = .changed
        }
    }

    override func touchesEnded(_: Set<UITouch>, with _: UIEvent) {
        state = state == .possible ? .failed : .ended
    }

    override func touchesCancelled(_: Set<UITouch>, with _: UIEvent) {
        state = .cancelled
    }

    override func reset() {
        super.reset()
        fingers.removeAll()
    }
}
