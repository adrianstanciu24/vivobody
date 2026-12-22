//
//  ThermalSculpture.swift
//  vivobody
//
//  Today's surface data belongs to the archived vertex order, not to
//  a camera angle or the shared exercise comparison palette.
//

import SceneKit
import UIKit

nonisolated enum ThermalSculpture {
    private static let travelKey = "fiberTravel"
    private static let lightKey = "studioLight"
    private static let originKey = "fiberOrigin"
    private static let scaleKey = "fiberScale"
    private static let breathKey = "breathAmplitude"
    private static let portraitKey = "workoutPortrait"
    private static let activationKey = "muscleActivation"

    static func install(in scene: SCNScene) {
        guard let pivot = scene.rootNode.childNode(withName: "bodyPivot", recursively: true) else { return }
        let flows = Bundle.main.url(forResource: "ThermalFlow", withExtension: "bin")
            .flatMap { try? Data(contentsOf: $0) }
            .flatMap { try? PropertyListDecoder().decode([String: Data].self, from: $0) } ?? [:]
        let filaments = UIImage(named: "ThermalFilaments")
        pivot.enumerateChildNodes { node, _ in
            guard let name = node.name else { return }
            install(on: node, flow: flows[name], filaments: filaments)
        }
    }

    static func install(on node: SCNNode, flow: Data?, filaments: UIImage?) {
        guard let geometry = node.geometry else { return }
        let material = SCNMaterial()
        material.lightingModel = .blinn
        material.shaderModifiers = [.geometry: respiration, .fragment: studio]
        material.diffuse.contents = UIColor.black
        material.setValue(Float(0), forKey: travelKey)
        material.setValue(Float(1), forKey: lightKey)
        material.setValue(Float(0), forKey: breathKey)
        material.setValue(Float(0), forKey: portraitKey)
        material.setValue(Float(1), forKey: activationKey)
        if let flow, let filaments, let mapped = mappedGeometry(geometry, flow: flow) {
            // Each mesh occupies a different, sometimes negative, interval
            // of the repeating U axis. Normalize travel, not the weave.
            let bounds = flow.withUnsafeBytes { bytes in
                let values = bytes.bindMemory(to: Float.self)
                var low = values[0], high = values[0]
                for i in stride(from: 0, to: values.count, by: 6) {
                    low = min(low, values[i])
                    high = max(high, values[i])
                }
                return (low, high)
            }
            material.setValue(bounds.0, forKey: originKey)
            material.setValue(1 / max(0.001, bounds.1 - bounds.0), forKey: scaleKey)
            node.geometry = mapped
            material.emission.contents = filaments
            material.emission.wrapS = .repeat
            material.emission.wrapT = .repeat
            material.emission.mipFilter = .linear
            material.emission.maxAnisotropy = 4
        } else {
            material.setValue(Float(0), forKey: originKey)
            material.setValue(Float(0), forKey: scaleKey)
            material.emission.contents = UIColor(white: 0.46, alpha: 1)
        }
        node.geometry?.materials = [material]
    }

    /// Silver flow UVs and the tendon fade share a 24-byte vertex record from
    /// export_thermal.py. Keep the original positions, normals and index buffers.
    private static func mappedGeometry(_ geometry: SCNGeometry, flow: Data) -> SCNGeometry? {
        guard let vertices = geometry.sources(for: .vertex).first,
              flow.count == vertices.vectorCount * 24 else { return nil }
        let uv = SCNGeometrySource(data: flow, semantic: .texcoord, vectorCount: vertices.vectorCount,
                                   usesFloatComponents: true, componentsPerVector: 2,
                                   bytesPerComponent: 4, dataOffset: 0, dataStride: 24)
        let fade = SCNGeometrySource(data: flow, semantic: .color, vectorCount: vertices.vectorCount,
                                     usesFloatComponents: true, componentsPerVector: 4,
                                     bytesPerComponent: 4, dataOffset: 8, dataStride: 24)
        return SCNGeometry(sources: [vertices, uv, fade] + geometry.sources(for: .normal),
                           elements: geometry.elements)
    }

    static func breathe(in scene: SCNScene, enabled: Bool) {
        scene.rootNode.enumerateChildNodes { node, _ in
            node.geometry?.firstMaterial?.setValue(Float(enabled ? 1 : 0), forKey: breathKey)
        }
    }

    struct Sweep {
        let material: SCNMaterial
        let start: Float
        let end: Float
        let key: String

        func apply(heat: Float, light: Float) {
            let fraction = key == lightKey ? light : heat
            material.setValue(start + (end - start) * fraction, forKey: key)
        }

        func activate(_ level: Float) {
            material.setValue(level, forKey: activationKey)
        }
    }

    static func transition(in scene: SCNScene, channels: [String: MuscleMapChannels],
                           focus: ThermalFocus, workoutPortrait: Bool, opening: Bool, duration: TimeInterval) -> [Sweep]
    {
        let selection = Set(focus.pick?.muscle.nodeNames ?? [])
        var sweeps: [Sweep] = []
        SCNTransaction.begin()
        SCNTransaction.animationDuration = duration
        SCNTransaction.animationTimingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        scene.rootNode.enumerateChildNodes { node, _ in
            guard let name = node.name, let material = node.geometry?.firstMaterial else { return }
            material.setValue(Float(workoutPortrait ? 1 : 0), forKey: portraitKey)
            // A tap can replace the entrance mid-turn. Carry the current
            // lighting into the new move even on meshes with no thermal data.
            let light: Float = opening ? 0 : material.value(forKey: lightKey) as? Float ?? 1
            if light < 1 {
                sweeps.append(Sweep(material: material, start: light, end: 1, key: lightKey))
            }
            let color: UIColor? = if selection.contains(name) {
                UIColor(red: 1, green: 0.73, blue: 0.24, alpha: 1)
            } else if !selection.isEmpty || channels[name]?.baseline != .trained {
                nil
            } else if !focus.history, let channel = channels[name], channel.intensity < 1 {
                channel.intensity >= MuscleRole.secondary.anatomyIntensity
                    ? UIColor(red: 0.64, green: 0.19, blue: 0.046, alpha: 1)
                    : UIColor(red: 0.35, green: 0.12, blue: 0.04, alpha: 1)
            } else {
                heat(channels[name]?.intensity ?? 0)
            }
            // Keep the outgoing color until the front has receded. A second
            // swipe starts at the current front, not the last destination.
            let start = material.value(forKey: travelKey) as? Float ?? 0
            let end: Float = color == nil ? 0 : 1
            if let color {
                SCNTransaction.disableActions = start == 0 || duration == 0
                material.diffuse.contents = color
            }
            if start != end {
                sweeps.append(Sweep(material: material, start: start, end: end, key: travelKey))
            }
        }
        SCNTransaction.commit()
        return sweeps
    }

    private static func heat(_ intensity: Double) -> UIColor {
        // A small ember distinguishes faded history from untouched graphite.
        let t = CGFloat(sqrt(min(1, max(0, intensity))))
        return UIColor(red: 0.13 + 0.87 * t, green: 0.032 + 0.43 * t,
                       blue: 0.012 + 0.095 * t, alpha: 1)
    }

    /// The date cursor can reverse several times within one camera move.
    /// Retarget from the last drawn values, not the last requested day.
    @MainActor
    final class History {
        private struct Fiber {
            let name: String
            let material: SCNMaterial
            var travel: Float = 0
            var intensity: Double?
            var target: Double?
        }

        private var fibers: [Fiber] = []
        private var changing: [Int] = []
        private var lastFrame: CFTimeInterval = 0
        private var remaining: TimeInterval = 0

        var active: Bool {
            !changing.isEmpty
        }

        init(pivot: SCNNode) {
            pivot.enumerateChildNodes { node, _ in
                if let name = node.name, let material = node.geometry?.firstMaterial {
                    self.fibers.append(Fiber(name: name, material: material))
                }
            }
        }

        func retarget(_ channels: [String: MuscleMapChannels], pick: ThermalFocus.Pick?, duration: TimeInterval) {
            let selected = pick?.muscle.nodeNames
            changing.removeAll(keepingCapacity: true)
            for i in fibers.indices {
                let name = fibers[i].name
                let channel = channels[name]
                let trained = channel?.baseline == .trained && (selected?.contains(name) ?? true)
                let target = trained ? channel?.intensity : nil
                fibers[i].target = target
                if fibers[i].intensity != target || fibers[i].travel != (trained ? 1 : 0) {
                    changing.append(i)
                }
            }
            if remaining == 0 {
                lastFrame = CACurrentMediaTime()
            }
            remaining = active ? duration : 0
            if duration == 0 {
                finish()
            }
        }

        func advance(at time: CFTimeInterval) {
            guard active, time > lastFrame else { return }
            let dt = time - lastFrame
            lastFrame = time
            guard dt < remaining else { return finish() }
            let rest = 1 - dt / remaining
            remaining -= dt
            apply(1 - rest * rest)
        }

        func finish() {
            if active {
                apply(1)
            }
            changing.removeAll(keepingCapacity: true)
            remaining = 0
        }

        private func apply(_ fraction: Double) {
            SCNTransaction.begin()
            SCNTransaction.disableActions = true
            for i in changing {
                let fiber = fibers[i]
                if let target = fiber.target, target != fiber.intensity {
                    let from = fiber.intensity ?? target
                    let value = fraction == 1 ? target : from + (target - from) * fraction
                    fiber.material.diffuse.contents = heat(value)
                    fibers[i].intensity = value
                }
                let end: Float = fiber.target == nil ? 0 : 1
                if fiber.travel != end {
                    let value = fraction == 1 ? end : fiber.travel + (end - fiber.travel) * Float(fraction)
                    fiber.material.setValue(value, forKey: travelKey)
                    fibers[i].travel = value
                }
                if fraction == 1 {
                    fibers[i].intensity = fiber.target
                }
            }
            SCNTransaction.commit()
        }
    }

    /// All meshes share the archive's coordinates. One continuous deformation
    /// across mesh boundaries keeps the rib cage and shoulders together.
    private static let respiration = """
    #pragma arguments
    float breathAmplitude;
    #pragma body
    float3 p = _geometry.position.xyz;
    float chest = smoothstep(1.00, 1.36, p.y) * (1.0 - smoothstep(1.44, 1.64, p.y));
    chest *= 1.0 - smoothstep(0.20, 0.41, abs(p.x));
    float rise = 0.5 - 0.5 * cos(scn_frame.time * 1.08);
    _geometry.position.xyz += float3(0.012 * p.x, 0.0034, 0.038 * (p.z + 0.05))
                            * (breathAmplitude * chest * rise);
    """

    /// Studio cards stay in view space while the filament map turns with the
    /// mesh. Emission holds the grayscale weave, not a light on the skeleton.
    private static let studio = """
    #pragma arguments
    float fiberTravel;
    float studioLight;
    float fiberOrigin;
    float fiberScale;
    float workoutPortrait;
    float muscleActivation;
    #pragma body
    float3 n = normalize(float3(_surface.normal));
    float3 viewDir = normalize(-float3(_surface.position));
    float3 ray = reflect(-viewDir, n);
    float edge = pow(1.0 - saturate(dot(n, viewDir)), 2.4);
    float key = saturate(dot(n, normalize(float3(-0.57, 0.76, 0.31))));
    float canopy = pow(saturate(dot(ray, normalize(float3(-0.35, 0.93, 0.23)))), 8.0);
    float blade = exp(-44.0 * (ray.x - 0.83) * (ray.x - 0.83))
                * smoothstep(-0.62, 0.28, ray.y) * (1.0 - smoothstep(-0.2, 0.9, ray.z));
    float strip = exp(-84.0 * (ray.x + 0.92) * (ray.x + 0.92))
                * smoothstep(-0.65, 0.45, ray.y);
    float rim = edge * edge * saturate(0.29 + 0.8 * n.y + 0.44 * n.x);
    float crown = pow(saturate(dot(n, normalize(float3(0.66, 0.74, 0.14)))), 28.0);
    float fiber = sqrt(saturate(float(_surface.emission.r)));
    float satin = 0.54 + 1.1 * fiber * fiber;
    float3 graphite = float3(0.0015, 0.0015, 0.0018) + 0.005 * key * key;
    float3 silver = float3(0.9, 0.94, 1.0) * (0.075 * blade + 0.57 * rim + 0.22 * crown);
    silver += float3(1.0, 0.94, 0.89) * (0.054 * strip + 0.041 * canopy);
    float3 heat = float3(_surface.diffuse.rgb) * muscleActivation;
    if (fiberTravel < 1.0) {
        float2 uv = float2(_surface.emissionTexcoord);
        float along = fiberScale > 0.0 ? saturate((uv.x - fiberOrigin) * fiberScale) : 0.5;
        float stagger = 0.05 * sin(uv.y * 143.0) + 0.08 * (0.5 - fiber);
        float front = 1.60 * fiberTravel - 0.30 - along - stagger;
        float lit = smoothstep(-0.18, 0.18, front);
        heat *= lit;
        heat.g *= 1.0 + 1.4 * (1.0 - lit);
    }
    // Roll off bright strands before tinting so the red channel doesn't
    // clip across the whole muscle and leave only yellow detail.
    float energy = (0.045 + 3.8 * fiber * fiber * fiber) * (0.68 + 0.92 * key);
    float peak = max(energy - 0.72, 0.0);
    float strand = min(energy, 0.72) + peak / (1.0 + peak);
    float3 fire = heat * strand;
    fire.g *= 0.54 + 0.36 * strand;
    fire.b *= 0.65 + 0.62 * strand;

    // Reserve the hottest light for the shoulder of the form, following
    // the weave even where the surface turns away from the camera.
    float grazingLight = edge * (0.28 + 1.45 * key) + 0.55 * canopy + 0.42 * blade;
    float glint = grazingLight * (0.25 + 1.65 * fiber * fiber);
    fire += heat.r * glint * float3(1.0, 0.52, 0.16);
    float3 reflection = mix(silver * satin, silver * float3(1.9, 1.15, 0.54), sqrt(heat.r));
    float3 outline = float3(0.84, 0.91, 1.0) * (0.38 * rim + 0.026 * crown);
    float3 silhouette = outline + 0.06 * graphite + 0.018 * silver;
    float3 finish = graphite + reflection;
    if (workoutPortrait > 0.5) {
        // Project onto a fixed print screen so dots don't stretch across grazing surfaces.
        float2 paper = _surface.position.xy / -_surface.position.z * scn_frame.projectionTransform[1][1] * 108.0;
        paper.x += 0.5 * floor(paper.y);
        float radius = mix(0.14, 0.67, smoothstep(0.0, 0.88, key));
        float ink = 1.0 - smoothstep(radius - 0.07, radius + 0.07, length(fract(paper) - 0.5));
        float3 matte = float3(0.92, 0.95, 1.0) * (0.006 + 0.017 * key) * (0.12 + 0.88 * ink);
        float grazing = edge * smoothstep(0.12, 0.85, n.y + 0.72 * n.x);
        matte += float3(0.88, 0.93, 1.0) * (0.105 * grazing + 0.009 * canopy);
        float unlit = 1.0 - smoothstep(0.0, 0.09, heat.r);
        finish = mix(finish, matte, unlit);

        if (fiberScale > 0.0 && fiberTravel > 0.0) {
            // Anchor the broken ink to the filament weave, not the camera.
            float2 weave = float2(_surface.emissionTexcoord) * float2(65.0, 92.0);
            float footprint = max(fwidth(weave.x), fwidth(weave.y));
            weave.x += floor(weave.y) * 0.5;
            float seed = fract(52.982 * fract(dot(floor(weave), float2(0.06711056, 0.00583715))));
            float fleck = 1.0 - smoothstep(0.10, 0.42, length(fract(weave) - 0.5));
            float grain = fleck * smoothstep(0.48, 0.95, seed) * (1.0 - smoothstep(0.32, 0.85, footprint));
            fire *= 1.0 - 0.62 * grain;
        }
    }
    _output.color.rgb = mix(silhouette, finish, studioLight) + fire;
    """
}
