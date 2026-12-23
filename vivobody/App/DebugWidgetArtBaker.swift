#if DEBUG

    //
    //  DebugWidgetArtBaker.swift
    //  vivobody
    //
    //  Renders the body artwork the widgets ship with, shown in the gallery and
    //  until the app has drawn the person's own workouts (WidgetFigureStudio):
    //  one figure per muscle group, an unlit figure from both sides, and the
    //  glow of each group alone, which the Heat widget stacks at the strength
    //  that group was trained.
    //

    import SceneKit
    import UIKit

    enum DebugWidgetArtBaker {
        private struct Shot {
            let name: String
            let pose: ThermalFocus.Pose
            let size: CGSize
            let lit: [Muscle: Double]
        }

        /// Uneven heat gives the form depth: the muscle people name first burns
        /// brightest and the ones that assist it stay ember red.
        private static let main: [MuscleGroup: [Muscle: Double]] = [
            .chest: [.pectoralisMajorClavicular: 1, .pectoralisMajorSternocostal: 0.62, .serratus: 0.1, .deltoidAnterior: 0.24],
            .back: [.lats: 1, .teresMajor: 0.7, .externalRotators: 0.3, .rhomboids: 0.5, .trapeziusUpper: 0.2,
                    .trapeziusMiddle: 0.5, .trapeziusLower: 0.55, .deltoidPosterior: 0.26],
            .shoulders: [.deltoidAnterior: 0.7, .deltoidLateral: 1, .deltoidPosterior: 0.8, .trapeziusUpper: 0.2],
            .arms: [.bicepsBrachii: 1, .brachialis: 0.8, .triceps: 0.7, .brachioradialis: 0.55, .flexorCarpiRadialis: 0.35,
                    .extensorCarpiRadialis: 0.35, .fingerFlexors: 0.3, .fingerExtensors: 0.3],
            .core: [.abs: 1, .obliques: 0.5, .serratus: 0.16],
            .legs: [.rectusFemoris: 1, .vasti: 0.62, .adductorMagnus: 0.2, .adductorLongusBrevis: 0.2, .gracilis: 0.2,
                    .sartorius: 0.24, .tensorFasciaeLatae: 0.3, .gastrocnemius: 0.35, .tibialisAnterior: 0.35],
        ]

        private static let portrait = CGSize(width: 1080, height: 1260)
        private static let close = CGSize(width: 900, height: 900)
        private static let figure = CGSize(width: 1000, height: 1400)
        private static let front = ThermalFocus.Pose(angle: -0.24, y: 0.90, field: 30.4)
        private static let rear = ThermalFocus.Pose(angle: .pi - 0.24, y: 0.90, field: 30.4)

        private static func shots() -> [Shot] {
            func shot(_ group: MuscleGroup, _ suffix: String, _ angle: Float, _ y: Float, _ field: CGFloat, _ size: CGSize, x: Float = 0) -> Shot {
                Shot(name: group.displayName + suffix, pose: .init(angle: angle, y: y, field: field, x: x), size: size, lit: main[group] ?? [:])
            }
            return [
                shot(.back, "", 2.72, 1.435, 11.2, portrait),
                shot(.chest, "", -0.43, 1.435, 11.2, portrait),
                shot(.shoulders, "", -0.62, 1.435, 11.2, portrait),
                shot(.arms, "", -0.62, 1.362, 14, portrait),
                shot(.core, "", -0.34, 1.328, 15, portrait),
                shot(.legs, "", -0.34, 1.112, 22, portrait),
                Shot(name: "Rest", pose: .init(angle: -0.43, y: 1.435, field: 11.2), size: portrait, lit: [:]),
                shot(.back, "Close", 2.72, 1.27, 8.4, close),
                shot(.chest, "Close", -0.43, 1.36, 7.4, close),
                shot(.shoulders, "Close", -0.62, 1.42, 6.4, close, x: 0.13),
                shot(.arms, "Close", -0.62, 1.24, 7.4, close, x: 0.22),
                shot(.core, "Close", -0.34, 1.14, 7.8, close),
                shot(.legs, "Close", -0.34, 0.72, 10.4, close),
            ]
        }

        @MainActor
        private static func bakeOpening(in folder: URL) {
            guard let scene = BodyModelScene.make(thermal: true),
                  let eye = scene.rootNode.childNodes.first(where: { $0.camera != nil }),
                  let pivot = scene.rootNode.childNode(withName: "bodyPivot", recursively: true) else { return }
            let renderer = SCNRenderer(device: MTLCreateSystemDefaultDevice(), options: nil)
            scene.background.contents = UIColor.clear
            renderer.scene = scene
            renderer.pointOfView = eye
            for pose in [ThermalFocus.Pose.portrait, .init(angle: -0.34, y: 0.65, field: 15.5)] {
                let focus = ThermalFocus(pose: pose, exerciseID: nil, history: false, pick: nil)
                let sweeps = ThermalSculpture.transition(in: scene, channels: [:], focus: focus,
                                                         workoutPortrait: false, opening: true, duration: 0)
                let move = ThermalMove(eye: eye, pivot: pivot, previous: nil, next: focus,
                                       opening: true, reveal: false, sweeps: sweeps)
                move.apply(0, eye: eye, pivot: pivot)
                let image = renderer.snapshot(atTime: 0, with: CGSize(width: 1600, height: 1600), antialiasingMode: .multisampling4X)
                let name = focus.cropped ? "TodayOpeningCropped.png" : "TodayOpening.png"
                try? image.pngData()?.write(to: folder.appendingPathComponent(name))
            }
        }

        /// `--bake-widget-art <folder>`; see `Scripts/install_widget_art.py`.
        @MainActor
        static func bakeIfRequested(arguments: [String] = CommandLine.arguments) {
            if let flag = arguments.firstIndex(of: "--bake-today-opening"), arguments.indices.contains(flag + 1) {
                bakeOpening(in: URL(fileURLWithPath: arguments[flag + 1], isDirectory: true))
                return
            }
            guard let flag = arguments.firstIndex(of: "--bake-widget-art"),
                  arguments.indices.contains(flag + 1) else { return }
            let folder = URL(fileURLWithPath: arguments[flag + 1], isDirectory: true)
            try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            guard let studio = WidgetFigureStudio() else { return }
            func save(_ image: UIImage?, _ name: String) {
                try? image?.pngData()?.write(to: folder.appendingPathComponent(name + ".png"))
            }
            for shot in shots() {
                save(render(shot.pose, size: shot.size, lit: shot.lit, in: studio), shot.name)
            }
            var glows: [String: [Double]] = [:]
            for (side, pose) in [("Front", front), ("Rear", rear)] {
                let dark = render(pose, size: figure, lit: [:], in: studio)
                save(dark, "Figure" + side)
                for group in MuscleGroup.allCases {
                    let lit = Dictionary(uniqueKeysWithValues: Muscle.allCases.filter { $0.group == group }.map { ($0, 1.0) })
                    guard let glow = glow(lit: render(pose, size: figure, lit: lit, in: studio), dark: dark) else { continue }
                    save(glow.image, "Glow" + group.displayName + side)
                    glows[group.displayName + side] = glow.frame
                }
            }
            try? JSONEncoder().encode(glows).write(to: folder.appendingPathComponent("glows.json"))
            try? Data("done".utf8).write(to: folder.appendingPathComponent("bake.done"))
        }

        private static func render(_ pose: ThermalFocus.Pose, size: CGSize, lit: [Muscle: Double], in studio: WidgetFigureStudio) -> UIImage {
            var channels: [String: MuscleMapChannels] = [:]
            for (muscle, intensity) in lit {
                for node in muscle.nodeNames {
                    channels[node] = MuscleMapChannels(intensity: intensity)
                }
            }
            return studio.render(ThermalFocus(pose: pose, exerciseID: nil, history: true, pick: nil), size: size, channels: channels)
        }

        /// What the group's light adds to the unlit figure, cropped to its own
        /// bounds at half size. The strongest channel becomes the alpha, so plain
        /// compositing adds the light back in every widget rendering mode.
        private static func glow(lit: UIImage, dark: UIImage?) -> (image: UIImage, frame: [Double])? {
            guard let dark, let a = pixels(lit), let b = pixels(dark), a.width == b.width else { return nil }
            let width = a.width, height = a.height
            var out = [UInt8](repeating: 0, count: a.bytes.count)
            var minX = width, minY = height, maxX = -1, maxY = -1
            for y in 0 ..< height {
                for x in 0 ..< width {
                    let i = (y * width + x) * 4
                    var peak: UInt8 = 0
                    for c in 0 ..< 3 where a.bytes[i + c] > b.bytes[i + c] {
                        out[i + c] = a.bytes[i + c] - b.bytes[i + c]
                        peak = max(peak, out[i + c])
                    }
                    guard peak > 14 else {
                        out[i] = 0; out[i + 1] = 0; out[i + 2] = 0
                        continue
                    }
                    out[i + 3] = peak
                    minX = min(minX, x); maxX = max(maxX, x)
                    minY = min(minY, y); maxY = max(maxY, y)
                }
            }
            guard maxX >= minX, let data = CGDataProvider(data: Data(out) as CFData),
                  let full = CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4,
                                     space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                     bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                                     provider: data, decode: nil, shouldInterpolate: true, intent: .defaultIntent),
                  let crop = full.cropping(to: CGRect(x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1))
            else { return nil }
            let format = UIGraphicsImageRendererFormat()
            format.scale = 1
            format.opaque = false
            let size = CGSize(width: ceil(CGFloat(crop.width) * 0.6), height: ceil(CGFloat(crop.height) * 0.6))
            let image = UIGraphicsImageRenderer(size: size, format: format).image { _ in
                UIImage(cgImage: crop).draw(in: CGRect(origin: .zero, size: size))
            }
            let w = Double(width), h = Double(height)
            return (image, [Double(minX) / w, Double(minY) / h, Double(crop.width) / w, Double(crop.height) / h])
        }

        private static func pixels(_ image: UIImage) -> (bytes: [UInt8], width: Int, height: Int)? {
            guard let source = image.cgImage else { return nil }
            var bytes = [UInt8](repeating: 0, count: source.width * source.height * 4)
            guard let context = CGContext(data: &bytes, width: source.width, height: source.height, bitsPerComponent: 8,
                                          bytesPerRow: source.width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
            context.draw(source, in: CGRect(x: 0, y: 0, width: source.width, height: source.height))
            return (bytes, source.width, source.height)
        }
    }
#endif
