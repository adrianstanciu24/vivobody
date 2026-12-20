#if DEBUG

    //
    //  DebugLibraryThumbnailBaker.swift
    //  vivobody
    //
    //  Renders one still per catalog demonstration into a host folder so the
    //  Library thumbnails can be regenerated from the How to perform demos.
    //

    import Foundation
    import UIKit

    enum DebugLibraryThumbnailBaker {
        /// Moment of the first rep (0...1 of its duration) and extra camera
        /// turn in radians, for demos whose default frame reads poorly at
        /// thumbnail size.
        struct Framing {
            var fraction = 0.5
            var turn = 0.0
        }

        static let overrides: [String: Framing] = [
            "45-degree-roman-chair-back-extension": Framing(fraction: 0.25),
            "barbell-clean-and-jerk": Framing(fraction: 0.75),
            "barbell-hip-thrust": Framing(turn: -0.8),
            "barbell-mid-thigh-clean-pull": Framing(fraction: 0.25),
            "barbell-stiff-leg-deadlift": Framing(fraction: 0.25),
            "bilateral-rope-cable-triceps-pushdown": Framing(turn: 0.8),
            "bodyweight-forward-step-up-21cm": Framing(fraction: 0.25),
            "box-jump-20-40-cm": Framing(fraction: 0.25),
            "chest-supported-dumbbell-rear-delt-row": Framing(turn: 0.8),
            "chin-up": Framing(fraction: 0.25),
            "conventional-barbell-deadlift": Framing(fraction: 0),
            "dead-bug": Framing(fraction: 0.25),
            "dumbbell-bent-over-row": Framing(fraction: 0.25),
            "dumbbell-single-leg-romanian-deadlift-contralateral-load": Framing(fraction: 0),
            "dumbbell-single-leg-romanian-deadlift-ipsilateral-load": Framing(fraction: 0),
            "ergo-fit-vector-seated-dip-press": Framing(fraction: 0.25),
            "fixed-leg-side-lying-lateral-trunk-lift": Framing(turn: 0.8),
            "half-kneeling-rotational-medicine-ball-throw": Framing(turn: 0.8),
            "high-handle-trap-bar-deadlift": Framing(fraction: 0.75),
            "ice-skaters": Framing(turn: 0.8),
            "ice-skaters-with-jump": Framing(fraction: 0),
            "kettlebell-single-leg-romanian-deadlift": Framing(turn: 0.8),
            "knee-push-up": Framing(fraction: 0.25),
            "kneeling-ab-wheel-rollout": Framing(fraction: 0.25),
            "kneeling-barbell-rollout": Framing(fraction: 0.25),
            "lateral-high-plank-walk": Framing(turn: 0.8),
            "low-handle-trap-bar-deadlift": Framing(fraction: 0),
            "medicine-ball-straight-leg-sit-up": Framing(fraction: 0.25),
            "prone-dumbbell-reverse-fly": Framing(turn: 0.8),
            "pull-up": Framing(fraction: 0.25),
            "push-up": Framing(fraction: 0.25),
            "seated-flywheel-hip-internal-rotation": Framing(fraction: 0.25),
            "single-arm-bent-over-row": Framing(turn: 0.8),
            "single-arm-cable-lat-pulldown": Framing(turn: 0.8),
            "single-arm-dumbbell-preacher-curl": Framing(turn: 0.8),
            "single-arm-lying-dumbbell-triceps-extension": Framing(fraction: 0.25),
            "single-arm-pronated-cable-triceps-pushdown": Framing(turn: 0.8),
            "standing-band-scapular-depression": Framing(fraction: 0.25),
            "standing-band-scapular-retraction": Framing(turn: 0.8),
            "standing-cable-chest-press": Framing(turn: 0.8),
            "standing-single-arm-landmine-press": Framing(turn: 0.8),
            "standing-single-arm-landmine-press-power-test": Framing(turn: 0.8),
            "technogym-bilateral-seated-hip-adduction": Framing(fraction: 0),
            "technogym-selection-machine-glute-kickback": Framing(fraction: 0.25),
            "trap-bar-squat": Framing(fraction: 0),
            "two-dumbbell-forward-step-up": Framing(fraction: 0.25),
            "two-hand-single-dumbbell-goblet-squat-to-press": Framing(fraction: 0.25),
            "two-hand-single-dumbbell-pullover": Framing(fraction: 0.25),
            "two-handed-dumbbell-overhead-triceps-extension": Framing(fraction: 0.25),
        ]

        /// `--bake-library-thumbnails <folder> [--bake-only <id,id>] [--bake-variants]`
        @MainActor
        static func bakeIfRequested(arguments: [String] = CommandLine.arguments) {
            guard let flag = arguments.firstIndex(of: "--bake-library-thumbnails"),
                  arguments.indices.contains(flag + 1) else { return }
            let folder = URL(fileURLWithPath: arguments[flag + 1], isDirectory: true)
            let only = arguments.firstIndex(of: "--bake-only")
                .flatMap { arguments.indices.contains($0 + 1) ? Set(arguments[$0 + 1].split(separator: ",").map(String.init)) : nil }
            try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            var missing: [String] = []
            for record in CatalogData.records where only?.contains(record.catalogID) ?? true {
                guard let movement = Demonstration(rawValue: record.catalogID) else {
                    missing.append(record.catalogID)
                    continue
                }
                let framing = overrides[record.catalogID] ?? Framing()
                let image = MovementDemo.still(movement, involvement: record.muscleInvolvement,
                                               fraction: framing.fraction, turn: framing.turn, pixels: 640)
                try? fitted(image, pixels: 204)?.pngData()?.write(to: folder.appendingPathComponent("\(record.catalogID).png"))
                guard arguments.contains("--bake-variants") else { continue }
                // Candidate frames for review: four moments of the rep, then two camera turns.
                let candidates = [(0.0, 0.0), (0.25, 0.0), (0.5, 0.0), (0.75, 0.0), (0.5, 0.8), (0.5, -0.8)]
                let variants = folder.appendingPathComponent("variants/\(record.catalogID)", isDirectory: true)
                try? FileManager.default.createDirectory(at: variants, withIntermediateDirectories: true)
                for (fraction, turn) in candidates {
                    let still = MovementDemo.still(movement, involvement: record.muscleInvolvement,
                                                   fraction: fraction, turn: turn, pixels: 640)
                    let name = String(format: "f%.2f_t%+.1f.png", fraction, turn)
                    try? fitted(still, pixels: 204)?.pngData()?.write(to: variants.appendingPathComponent(name))
                }
            }
            let report = missing.isEmpty ? "done" : "done; no demonstration: " + missing.joined(separator: ",")
            try? Data(report.utf8).write(to: folder.appendingPathComponent("bake.done"))
        }

        /// Crops to the drawn figure and equipment so every exercise fills the
        /// thumbnail regardless of how much of the demo frame it occupies.
        private static func fitted(_ image: UIImage, pixels: CGFloat) -> UIImage? {
            guard let source = image.cgImage else { return nil }
            let width = source.width, height = source.height
            var rgba = [UInt8](repeating: 0, count: width * height * 4)
            guard let scan = CGContext(data: &rgba, width: width, height: height, bitsPerComponent: 8,
                                       bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                                       bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
            scan.draw(source, in: CGRect(x: 0, y: 0, width: width, height: height))
            var minX = width, minY = height, maxX = -1, maxY = -1
            for y in 0 ..< height {
                for x in 0 ..< width where rgba[(y * width + x) * 4 + 3] > 12 {
                    minX = min(minX, x); maxX = max(maxX, x)
                    minY = min(minY, y); maxY = max(maxY, y)
                }
            }
            guard maxX >= minX, maxY >= minY else { return image }
            let side = CGFloat(max(maxX - minX, maxY - minY) + 1) * 1.04
            let scale = pixels / side
            let format = UIGraphicsImageRendererFormat()
            format.scale = 1
            format.opaque = false
            return UIGraphicsImageRenderer(size: CGSize(width: pixels, height: pixels), format: format).image { _ in
                // Rows in the scan buffer run top-down like UIKit, so no flip is needed.
                let centerX = CGFloat(minX + maxX + 1) / 2
                let centerY = CGFloat(minY + maxY + 1) / 2
                let origin = CGPoint(x: pixels / 2 - centerX * scale, y: pixels / 2 - centerY * scale)
                image.draw(in: CGRect(origin: origin, size: CGSize(width: CGFloat(width) * scale, height: CGFloat(height) * scale)))
            }
        }
    }
#endif
