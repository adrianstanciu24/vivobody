//
//  ExerciseExposure.swift
//  vivobody
//
//  The active exercise uses its own muscle roles rather than the training history map.
//

import SceneKit
import SwiftUI
import VivoKit

/// The pager pre-mounts its neighbors. Only the selected instrument leases the
/// workout's scene, which survives page changes and never reloads on a scrub.
@MainActor
final class ExposureScene {
    lazy var scene = BodyModelScene.make(theme: .dark)
    private var channels: [String: MuscleMapChannels]?
    private var light = false

    func pose(group: MuscleGroup, involvement: Muscle.Involvement, weight: Double, light: Bool) {
        guard let scene, let pivot = scene.rootNode.childNode(withName: "bodyPivot", recursively: true),
              let eye = scene.rootNode.childNodes.first(where: { $0.camera != nil }) else { return }
        let target = involvement.primary
        let back = target.contains { [.triceps, .deltoidPosterior, .bicepsFemoris, .medialHamstrings, .gluteMax, .gluteMed].contains($0) }
        let angle: Float
        let height: Float
        let offset: Float
        switch group {
        case .back:
            (angle, height, offset) = (3.5, target.contains(.lumbarExtensors) ? 1.12 : 1.36, -0.16)
        case .legs:
            let calf = target.contains(.soleus) || target.contains(.gastrocnemius)
            (angle, height, offset) = (back || calf ? 3.48 : 0.27, calf ? 0.3 : target.contains(.gluteMax) ? 0.85 : 0.64, -0.21)
        case .chest: (angle, height, offset) = (-0.32, 1.34, -0.22)
        case .arms: (angle, height, offset) = (back ? 2.92 : -0.54, 1.25, -0.38)
        case .shoulders: (angle, height, offset) = (back ? 3.2 : -0.42, 1.42, -0.32)
        case .core: (angle, height, offset) = (-0.41, 1.12, -0.21)
        }
        pivot.eulerAngles.y = angle + Float(0.10 * sin(weight / 38))
        eye.position = SCNVector3(offset, height, 3.7)
        eye.camera?.fieldOfView = 10.47
        let levels = involvement.anatomyNodeChannels
        guard channels != levels || self.light != light else { return }
        channels = levels
        self.light = light
        pivot.enumerateChildNodes { node, _ in
            guard let material = node.geometry?.firstMaterial else { return }
            let heat = levels[node.name ?? ""]?.adaptation ?? 0
            material.lightingModel = .blinn
            material.diffuse.contents = UIColor(red: heat, green: light ? 1 : 0, blue: 0, alpha: 1)
            material.shaderModifiers = [.fragment: Self.thermal]
        }
    }

    /// Diffuse red encodes exercise involvement, green selects the ink on paper.
    private static let thermal = """
    #pragma body
    float3 n = normalize(float3(_surface.normal));
    float heat = sqrt(float(_surface.diffuse.r));
    float key = saturate(dot(n,normalize(float3(-.72,.92,.54))));
    float fill = saturate(dot(n,normalize(float3(.9,.38,.22))));
    float rim = pow(1.-saturate(n.z),3.);
    float spec = pow(saturate(dot(n,normalize(float3(-.4,.42,.91)))),32.);
    float stripe = pow(saturate(dot(n,normalize(float3(.68,.42,.56)))),14.);
    float energy = (.08+.56*key+.46*fill+.34*stripe+.36*spec+.37*rim)*(.61+.9*heat);
    float3 k = mix(float3(.07,.042,.033),float3(1.,.266,.035),smoothstep(.03,.7,energy));
    k += float3(.64,.72,.52)*smoothstep(.57,1.23,energy);
    float2 pixel = float2(_surface.position.xy) * (5400./abs(_surface.position.z));
    float grain = .2*(fract(52.982*fract(dot(pixel,float2(.06711056,.00583715))))-.5);
    float dots = 1.-smoothstep(.39,.54,length(fract(pixel/6.)-.5)+.17-.19*energy);
    float3 dark = k*(.58+.42*dots)+grain;
    float3 ivory = mix(float3(.27,.21,.17),float3(.97,.30,.024),min(1.,heat*1.4))*(.46+energy*.74)+grain;
    float3 color = mix(dark,ivory,float(_surface.diffuse.g));
    _output.color.rgb = pow(saturate(color), float3(1.78));
    """
}

private struct ExposureModel: UIViewRepresentable {
    let owner: ExposureScene
    let group: MuscleGroup
    let involvement: Muscle.Involvement
    let weight: Double

    func makeUIView(context _: Context) -> SCNView {
        let view = SCNView()
        view.backgroundColor = .clear
        view.isUserInteractionEnabled = false
        view.scene = owner.scene
        view.pointOfView = view.scene?.rootNode.childNodes.first { $0.camera != nil }
        return view
    }

    func updateUIView(_: SCNView, context: Context) {
        owner.pose(group: group, involvement: involvement, weight: weight, light: context.environment.colorScheme == .light)
    }
}

struct ExerciseExposure: View {
    let owner: ExposureScene
    let group: MuscleGroup
    let involvement: Muscle.Involvement
    let weight: Double

    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            ExposureModel(owner: owner, group: group, involvement: involvement, weight: reduceMotion ? 0 : weight)
                .mask {
                    LinearGradient(stops: [
                        .init(color: .clear, location: 0.31), .init(color: .black.opacity(0.28), location: 0.55),
                        .init(color: .black, location: 0.89)
                    ], startPoint: .leading, endPoint: .trailing)
                }
                .opacity(contrast == .increased ? 0.32 : scheme == .light ? 0.71 : 0.93)
            Canvas { context, size in
                var grid = Path()
                var crosses = Path()
                for x in stride(from: size.width - 10, through: 0, by: -32) {
                    grid.move(to: .init(x: x, y: 0))
                    grid.addLine(to: .init(x: x, y: size.height))
                }
                for y in stride(from: CGFloat(0), through: size.height, by: 32) {
                    grid.move(to: .init(x: 0, y: y))
                    grid.addLine(to: .init(x: size.width, y: y))
                    if y.truncatingRemainder(dividingBy: 64) == 0 {
                        for x in [size.width - 10, size.width - 74] {
                            crosses.addLines([.init(x: x - 3, y: y), .init(x: x + 3, y: y)])
                            crosses.addLines([.init(x: x, y: y - 3), .init(x: x, y: y + 3)])
                        }
                    }
                }
                context.stroke(grid, with: .color(Ink.primary.opacity(0.065)), lineWidth: 0.6)
                context.stroke(crosses, with: .color(Ink.primary.opacity(0.32)), lineWidth: 0.7)
            }
        }
        .mask {
            LinearGradient(stops: [
                .init(color: .clear, location: 0.04), .init(color: .black, location: 0.29),
                .init(color: .black, location: 0.58), .init(color: .clear, location: 0.99)
            ], startPoint: .top, endPoint: .bottom)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
