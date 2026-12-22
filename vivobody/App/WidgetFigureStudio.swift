//
//  WidgetFigureStudio.swift
//  vivobody
//
//  Renders Today's figure into images. The extension cannot load the 26 MB
//  body model inside its memory limit, so the app draws each workout for it
//  with the same muscles, colors and camera the Today screen uses.
//

import CryptoKit
import SceneKit
import UIKit
import VivoKit

/// Not tied to the main actor: loading the model takes long enough to drop frames.
final nonisolated class WidgetFigureStudio {
    private let scene: SCNScene
    private let eye: SCNNode
    private let pivot: SCNNode
    private let renderer = SCNRenderer(device: MTLCreateSystemDefaultDevice(), options: nil)

    init?() {
        guard let scene = BodyModelScene.make(thermal: true),
              let eye = scene.rootNode.childNodes.first(where: { $0.camera != nil }),
              let pivot = scene.rootNode.childNode(withName: "bodyPivot", recursively: true) else { return nil }
        self.scene = scene
        self.eye = eye
        self.pivot = pivot
        scene.background.contents = UIColor.clear
        renderer.autoenablesDefaultLighting = false
        renderer.scene = scene
        renderer.pointOfView = eye
    }

    func render(_ focus: ThermalFocus, size: CGSize, channels: [String: MuscleMapChannels]) -> UIImage {
        let pose = focus.pose
        let sweeps = ThermalSculpture.transition(in: scene, channels: channels, focus: focus,
                                                 workoutPortrait: false, opening: false, duration: 0)
        SCNTransaction.begin()
        SCNTransaction.disableActions = true
        for sweep in sweeps {
            sweep.apply(heat: 1, light: 1)
        }
        pivot.eulerAngles.y = pose.angle
        eye.position = SCNVector3(pose.x, pose.y, Float(ThermalMove.cameraZ))
        eye.eulerAngles = SCNVector3Zero
        eye.camera?.fieldOfView = pose.field
        SCNTransaction.commit()
        return renderer.snapshot(atTime: 0, with: size, antialiasingMode: .multisampling4X)
    }
}

/// One workout's muscles as the two images the Today widget places.
nonisolated struct WidgetFigure {
    let involvement: Muscle.Involvement

    /// Raise this when the drawing changes, so stored images are replaced.
    private static let edition = 1
    private static let portraitSide: CGFloat = 1100
    private static let closeSide: CGFloat = 820

    var files: TrainingBoard.Figure {
        let muscles = involvement.contributions.map { "\($0.muscle.rawValue):\($0.role.rawValue)" }.sorted().joined(separator: ",")
        let key = SHA256.hash(data: Data(muscles.utf8)).prefix(8).map { String(format: "%02x", $0) }.joined()
        return .init(portrait: "figure\(Self.edition)-\(key).png", close: "figure\(Self.edition)-\(key)-close.png")
    }

    func portrait(in studio: WidgetFigureStudio) -> Data? {
        let focus = ThermalFocus(pose: .framing(involvement), exerciseID: nil, history: false, pick: nil)
        return image(focus, side: Self.portraitSide, in: studio)
    }

    /// The trained area alone, for the small and medium widgets.
    func close(in studio: WidgetFigureStudio) -> Data? {
        let pose = ThermalFocus.Pose.framing(involvement)
        let y: Float = pose.field > 30 ? 0.94 : pose.y > 1 ? pose.y - 0.08 : pose.y + 0.05
        let tight = ThermalFocus.Pose(angle: pose.angle, y: y, field: pose.field * 0.66)
        return image(ThermalFocus(pose: tight, exerciseID: nil, history: false, pick: nil), side: Self.closeSide, in: studio)
    }

    private func image(_ focus: ThermalFocus, side: CGFloat, in studio: WidgetFigureStudio) -> Data? {
        let size = CGSize(width: side, height: side)
        let figure = studio.render(focus, size: size, channels: involvement.anatomyNodeChannels)
        // A leg close-up cuts the torso, so its top edge fades as it does on
        // Today. The square is wider than Today's stage and would show the hands.
        guard focus.cropped else { return figure.pngData() }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = false
        return UIGraphicsImageRenderer(size: size, format: format).pngData { context in
            figure.draw(in: CGRect(origin: .zero, size: size))
            let colors = [UIColor.clear.cgColor, UIColor.black.cgColor] as CFArray
            guard let fade = CGGradient(colorsSpace: nil, colors: colors, locations: [0.075, 0.21]),
                  let left = CGGradient(colorsSpace: nil, colors: colors, locations: [0.18, 0.26]) else { return }
            let options: CGGradientDrawingOptions = [.drawsBeforeStartLocation, .drawsAfterEndLocation]
            context.cgContext.setBlendMode(.destinationIn)
            context.cgContext.drawLinearGradient(fade, start: .zero, end: CGPoint(x: 0, y: side), options: options)
            context.cgContext.drawLinearGradient(left, start: .zero, end: CGPoint(x: side, y: 0), options: options)
            context.cgContext.drawLinearGradient(left, start: CGPoint(x: side, y: 0), end: .zero, options: options)
        }
    }
}
