//
//  BodyModelScene.swift
//  vivobody
//
//  Builds the SceneKit scene for the anatomical body model shown as
//  the hero on the Today screen. The geometry ships as a single baked
//  archive — `BodyModel.scn` — assembled from ~240 per-muscle meshes
//  under a node named "bodyPivot" (the rotation anchor). This type
//  loads that archive, then layers on the things that are cheap to
//  keep in code rather than bake into the file: a camera, a 3-light
//  rig, and per-part PBR materials.
//
//  Muscles are coloured through `MuscleColor`: Today supplies chronic
//  development, while Exercise Detail supplies temporary anatomy-role
//  intensity. The input is a generic channel map keyed by node name.
//  The skeleton and connective tissue keep fixed anatomical tones per
//  theme; absent nodes render at the neutral no-data baseline.
//
//  Everything is themed (see `BodyModelTheme`): on the dark stage the
//  figure separates by being LIGHTER than black — bright rim lights
//  carving the silhouette, a flush that glows hotter. On the light
//  page it separates by being DARKER than the page — deeper tones,
//  rims dialled way down (bright edges would erase the silhouette
//  into the page), and a flush that deepens to a burnt ember.
//

import SceneKit
import UIKit

enum BodyModelScene {
    /// Loads the baked geometry, applies themed materials + lights,
    /// and adds the camera. `channels` maps a mesh's node name to its
    /// muscle-map channels; absent nodes render at no-data. Returns nil
    /// only if the bundled archive is missing
    /// (a build-packaging error, not a runtime condition).
    static func make(
        channels: [String: MuscleMapChannels] = [:],
        theme: BodyModelTheme
    ) -> SCNScene? {
        let interval = GraphicsPerformanceSignposts.begin("BodyModelScene.make")
        defer { GraphicsPerformanceSignposts.end("BodyModelScene.make", interval) }

        guard let url = Bundle.main.url(forResource: "BodyModel", withExtension: "scn") else {
            return nil
        }

        let loadInterval = GraphicsPerformanceSignposts.begin("BodyModelScene.loadArchive")
        let scene = try? SCNScene(url: url)
        GraphicsPerformanceSignposts.end("BodyModelScene.loadArchive", loadInterval)
        guard let scene else { return nil }

        apply(channels: channels, theme: theme, to: scene)
        configureCamera(scene: scene)
        return scene
    }

    /// Re-tint an already-built scene's muscles + light rig for new
    /// training data or a colour-scheme flip, without reloading the
    /// 26 MB archive. Used by the SwiftUI wrapper when the development
    /// map or the resolved appearance changes. A non-zero `transition`
    /// cross-fades each muscle from its current tone to the new one
    /// instead of snapping — the first data-driven tint typically lands
    /// well after the figure is on screen, and an instant flush reads
    /// as a glitch.
    static func apply(
        channels: [String: MuscleMapChannels],
        theme: BodyModelTheme,
        to scene: SCNScene,
        transition: TimeInterval = 0
    ) {
        let interval = GraphicsPerformanceSignposts.begin("BodyModelScene.apply")
        defer { GraphicsPerformanceSignposts.end("BodyModelScene.apply", interval) }

        if let pivot = scene.rootNode.childNode(withName: "bodyPivot", recursively: true) {
            applyMaterials(
                pivot: pivot,
                channels: channels,
                theme: theme,
                transition: transition
            )
        }
        configureLighting(scene: scene, theme: theme)
    }

    // MARK: - Camera

    private static func configureCamera(scene: SCNScene) {
        let interval = GraphicsPerformanceSignposts.begin("BodyModelScene.configureCamera")
        defer { GraphicsPerformanceSignposts.end("BodyModelScene.configureCamera", interval) }

        let cameraNode = SCNNode()
        let camera = SCNCamera()
        camera.fieldOfView = 36
        camera.zNear = 0.01
        camera.zFar = 100
        cameraNode.camera = camera
        cameraNode.position = SCNVector3(0, 0.9, 3.0)
        cameraNode.look(at: SCNVector3(0, 0.9, 0))
        scene.rootNode.addChildNode(cameraNode)
    }

    // MARK: - Lighting

    /// The whole rig lives under one named container so a theme flip
    /// can swap it atomically.
    private static let lightRigName = "lightRig"

    private static func configureLighting(scene: SCNScene, theme: BodyModelTheme) {
        let interval = GraphicsPerformanceSignposts.begin("BodyModelScene.configureLighting")
        defer { GraphicsPerformanceSignposts.end("BodyModelScene.configureLighting", interval) }

        scene.rootNode.childNode(withName: lightRigName, recursively: false)?
            .removeFromParentNode()

        let rig = SCNNode()
        rig.name = lightRigName

        // The rig is deliberately warm. A neutral white key over the
        // gray base meshes read clinical — an anatomy plate, not a
        // living body. A warm key + warm ambient pulls the whole
        // figure toward the app's warm accent temperature; a faintly
        // cool fill is kept only to preserve cross-form modelling.
        //
        // Per theme: the dark stage runs the key warmer and the rims
        // hot, carving the silhouette out of black. The light page
        // cools the key a touch, neutralises the ambient so shadows read gray-warm
        // rather than muddy, and drops the rims to a whisper — bright
        // edges separate a figure from black but erase it into a
        // near-white page; there, separation comes from the figure
        // being darker than the page.
        let keyLight = SCNNode()
        keyLight.light = SCNLight()
        keyLight.light?.type = .directional
        keyLight.light?.intensity = theme == .dark ? 1000 : 900
        keyLight.light?.color = theme == .dark
            ? UIColor(red: 1.0, green: 0.96, blue: 0.90, alpha: 1)
            : UIColor(red: 1.0, green: 0.97, blue: 0.94, alpha: 1)
        keyLight.eulerAngles = SCNVector3(-0.5, 0.5, 0)
        rig.addChildNode(keyLight)

        let fillLight = SCNNode()
        fillLight.light = SCNLight()
        fillLight.light?.type = .directional
        fillLight.light?.intensity = theme == .dark ? 460 : 420
        fillLight.light?.color = theme == .dark
            ? UIColor(red: 0.86, green: 0.89, blue: 0.96, alpha: 1)
            : UIColor(red: 0.88, green: 0.90, blue: 0.95, alpha: 1)
        fillLight.eulerAngles = SCNVector3(-0.2, -0.8, 0)
        rig.addChildNode(fillLight)

        let ambient = SCNNode()
        ambient.light = SCNLight()
        ambient.light?.type = .ambient
        ambient.light?.intensity = theme == .dark ? 300 : 340
        ambient.light?.color = theme == .dark
            ? UIColor(red: 0.62, green: 0.56, blue: 0.48, alpha: 1)
            : UIColor(red: 0.62, green: 0.59, blue: 0.55, alpha: 1)
        rig.addChildNode(ambient)

        // Grazing rim lights placed behind the figure. One cool, one
        // warm for depth. Strong on the dark stage (they carve the
        // silhouette); faint on the light page (they'd erase it).
        let rimIntensity: CGFloat = theme == .dark ? 1800 : 650

        let leftRim = SCNNode()
        leftRim.light = SCNLight()
        leftRim.light?.type = .directional
        leftRim.light?.intensity = rimIntensity
        leftRim.light?.color = UIColor(red: 0.85, green: 0.92, blue: 1.0, alpha: 1)
        leftRim.eulerAngles = SCNVector3(-0.2, -2.6, 0)
        rig.addChildNode(leftRim)

        let rightRim = SCNNode()
        rightRim.light = SCNLight()
        rightRim.light?.type = .directional
        rightRim.light?.intensity = rimIntensity
        rightRim.light?.color = UIColor(red: 1.0, green: 0.92, blue: 0.85, alpha: 1)
        rightRim.eulerAngles = SCNVector3(-0.2, 2.6, 0)
        rig.addChildNode(rightRim)

        scene.rootNode.addChildNode(rig)
    }

    // MARK: - Materials

    /// The per-mesh surface description: everything about a material
    /// that varies by part, theme, or training data. Metalness and the
    /// PBR lighting model are constant across the figure.
    private struct Tone {
        var color: UIColor
        var roughness: CGFloat

        init(red: CGFloat, green: CGFloat, blue: CGFloat, roughness: CGFloat) {
            color = UIColor(red: red, green: green, blue: blue, alpha: 1)
            self.roughness = roughness
        }
    }

    /// Marks materials this type installed. The archive ships its own
    /// materials, possibly shared between meshes, so those are always
    /// replaced rather than mutated — tinting one in place would tint
    /// every mesh that shares it.
    private static let managedMaterialName = "vivobody.bodyModel"
    private static let tintAnimationKey = "vivobody.tint"
    private static let roughnessAnimationKey = "vivobody.roughness"

    /// Channels for a muscle without data or anatomy context.
    private static let untrainedChannels = MuscleMapChannels.noData

    /// A muscle's tone from its channels via the `MuscleColor` map:
    /// intensity sets the diffuse (trained base → vivid orange on the
    /// theme's ramp). Higher intensity reads a touch glossier.
    private static func muscleTone(
        for channels: MuscleMapChannels,
        theme: BodyModelTheme
    ) -> Tone {
        let c = MuscleColor.rgb(for: channels, theme: theme)
        return Tone(
            red: CGFloat(c.red), green: CGFloat(c.green), blue: CGFloat(c.blue),
            roughness: 0.70 - 0.25 * CGFloat(max(0, min(1, channels.adaptation)))
        )
    }

    /// Fixed anatomical tones, one step darker on the light page so
    /// bone and tendon stay below the page's luminance — at the dark
    /// values' brightness they'd vanish into near-white.
    private static func tissueTone(for theme: BodyModelTheme) -> Tone {
        theme == .dark
            ? Tone(red: 0.70, green: 0.70, blue: 0.70, roughness: 0.6)
            : Tone(red: 0.56, green: 0.56, blue: 0.56, roughness: 0.6)
    }

    private static func boneTone(for theme: BodyModelTheme) -> Tone {
        theme == .dark
            ? Tone(red: 0.85, green: 0.82, blue: 0.75, roughness: 0.8)
            : Tone(red: 0.72, green: 0.68, blue: 0.61, roughness: 0.8)
    }

    private static let connectiveTissue: Set<String> = [
        "Iliotibial_Tract_L", "Iliotibial_Tract_R"
    ]

    private static func applyMaterials(
        pivot: SCNNode,
        channels: [String: MuscleMapChannels],
        theme: BodyModelTheme,
        transition: TimeInterval
    ) {
        let interval = GraphicsPerformanceSignposts.begin("BodyModelScene.applyMaterials")
        defer { GraphicsPerformanceSignposts.end("BodyModelScene.applyMaterials", interval) }

        let bone = boneTone(for: theme)
        let tissue = tissueTone(for: theme)
        // Tint per mesh, keyed off each mesh's own name, so the figure
        // colours correctly no matter how the archive nests its nodes.
        // Group nodes (no geometry) are skipped, so a grouping node can
        // never propagate its material over the muscles beneath it.
        pivot.enumerateChildNodes { node, _ in
            guard let geometry = node.geometry, let name = node.name else { return }
            node.opacity = 1
            let tone = toneFor(name: name, channels: channels, theme: theme, bone: bone, tissue: tissue)
            // Once a mesh carries our material, re-tints mutate it in
            // place and explicitly animate its color; swapping in a new
            // material would snap.
            if geometry.materials.count == 1,
               let material = geometry.materials.first,
               material.name == managedMaterialName
            {
                set(tone, on: material, transition: transition)
            } else {
                let material = SCNMaterial()
                material.name = managedMaterialName
                material.metalness.contents = 0.12
                material.lightingModel = .physicallyBased
                set(tone, on: material, transition: 0)
                geometry.materials = [material]
            }
        }
    }

    private static func set(
        _ tone: Tone,
        on material: SCNMaterial,
        transition: TimeInterval
    ) {
        let previousColor = material.diffuse.contents
        let previousRoughness = material.roughness.contents

        material.diffuse.contents = tone.color
        material.roughness.contents = tone.roughness

        guard transition > 0 else { return }

        let timing = CAMediaTimingFunction(name: .easeInEaseOut)
        let colorAnimation = CABasicAnimation(keyPath: "contents")
        colorAnimation.fromValue = previousColor
        colorAnimation.toValue = tone.color
        colorAnimation.duration = transition
        colorAnimation.timingFunction = timing
        material.diffuse.addAnimation(colorAnimation, forKey: tintAnimationKey)

        let roughnessAnimation = CABasicAnimation(keyPath: "contents")
        roughnessAnimation.fromValue = previousRoughness
        roughnessAnimation.toValue = tone.roughness
        roughnessAnimation.duration = transition
        roughnessAnimation.timingFunction = timing
        material.roughness.addAnimation(
            roughnessAnimation,
            forKey: roughnessAnimationKey
        )
    }

    private static func toneFor(
        name: String,
        channels: [String: MuscleMapChannels],
        theme: BodyModelTheme,
        bone: Tone,
        tissue: Tone
    ) -> Tone {
        if name == "Skeleton" {
            return bone
        }
        if connectiveTissue.contains(name) {
            return tissue
        }
        // Every muscle — including untrained ones and the display-only
        // face/hand meshes that no exercise targets — rides the same
        // map, so the body reads uniformly until training data lights
        // specific muscles up.
        return muscleTone(
            for: channels[name] ?? untrainedChannels,
            theme: theme
        )
    }
}
