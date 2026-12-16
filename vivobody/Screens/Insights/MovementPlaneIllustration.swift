//
//  MovementPlaneIllustration.swift
//  vivobody
//
import SwiftUI
import VivoKit

struct MovementPlaneIllustration: View {
    let plane: MovementPlane

    static let designSize = CGSize(width: 64, height: 72)

    var body: some View {
        Canvas { context, size in
            let scale = min(size.width / 164, size.height / 166)
            context.translateBy(x: size.width / 2, y: size.height / 2)
            context.scaleBy(x: scale, y: scale)

            let sheet = sheetPath
            context.fill(sheet, with: .color(Tint.primary.opacity(0.15)))
            var screen = context
            screen.clip(to: sheet)
            screen.fill(Self.halftone, with: .color(Tint.primary))
            context.stroke(sheet, with: .color(Tint.primary), lineWidth: 2)

            context.fill(Self.farSide, with: .color(Ink.tertiary))
            context.fill(Self.silhouette, with: .color(Ink.primary))

            // Only the part of the sheet in front of the figure tints the silhouette.
            switch plane {
            case .sagittal:
                context.clip(to: Path(CGRect(x: 0, y: -82, width: 82, height: 164)))
            case .frontal:
                break
            case .transverse:
                context.clip(to: Path(CGRect(x: -82, y: 0, width: 164, height: 82)))
            }
            context.fill(sheet, with: .color(Tint.primary.opacity(0.33)))
            context.stroke(sheet, with: .color(Tint.primary), lineWidth: 2)
        }
        .accessibilityHidden(true)
    }

    private var sheetPath: Path {
        let corners: [CGPoint] = switch plane {
        case .sagittal:
            [.init(x: -29, y: -80), .init(x: 29, y: -50), .init(x: 29, y: 81), .init(x: -29, y: 51)]
        case .frontal:
            [.init(x: -51, y: -54), .init(x: 51, y: -78), .init(x: 51, y: 53), .init(x: -51, y: 77)]
        case .transverse:
            [.init(x: -80, y: -4), .init(x: 22, y: -28), .init(x: 80, y: 2), .init(x: -22, y: 26)]
        }
        return Path { path in
            path.addLines(corners)
            path.closeSubpath()
        }
    }

    private static let halftone = Path { path in
        for y in stride(from: -80, through: 80, by: 4) {
            for x in stride(from: -80, through: 80, by: 4) {
                path.addEllipse(in: CGRect(x: x, y: y, width: 2, height: 2))
            }
        }
    }

    private static let farSide = Path { path in
        path.move(to: .init(x: 3, y: -41))
        path.addQuadCurve(to: .init(x: 21, y: -32), control: .init(x: 21, y: -42))
        path.addLine(to: .init(x: 24, y: 5))
        path.addQuadCurve(to: .init(x: 17, y: 9), control: .init(x: 23, y: 14))
        path.addLine(to: .init(x: 11, y: -22))
        path.addLine(to: .init(x: 9, y: 3))
        path.addLine(to: .init(x: 15, y: 53))
        path.addLine(to: .init(x: 21, y: 58))
        path.addQuadCurve(to: .init(x: 9, y: 61), control: .init(x: 22, y: 62))
        path.addLine(to: .init(x: -3, y: 11))
        path.closeSubpath()
    }

    private static let silhouette = Path { path in
        path.move(to: .init(x: -6, y: -61))
        path.addQuadCurve(to: .init(x: 5, y: -68), control: .init(x: -5, y: -70))
        path.addQuadCurve(to: .init(x: 13, y: -58), control: .init(x: 14, y: -67))
        path.addLine(to: .init(x: 15, y: -54))
        path.addLine(to: .init(x: 12, y: -53))
        path.addQuadCurve(to: .init(x: 6, y: -45), control: .init(x: 11, y: -44))
        path.addLine(to: .init(x: 6, y: -41))
        path.addLine(to: .init(x: 14, y: -37))
        path.addQuadCurve(to: .init(x: 14, y: -20), control: .init(x: 19, y: -33))
        path.addLine(to: .init(x: 10, y: -7))
        path.addLine(to: .init(x: 12, y: 4))
        path.addLine(to: .init(x: 2, y: 19))
        path.addLine(to: .init(x: -4, y: 59))
        path.addLine(to: .init(x: 3, y: 64))
        path.addQuadCurve(to: .init(x: -15, y: 66), control: .init(x: 3, y: 68))
        path.addLine(to: .init(x: -14, y: 34))
        path.addLine(to: .init(x: -15, y: 6))
        path.addLine(to: .init(x: -12, y: -7))
        path.addLine(to: .init(x: -17, y: -25))
        path.addLine(to: .init(x: -21, y: 10))
        path.addQuadCurve(to: .init(x: -28, y: 12), control: .init(x: -23, y: 17))
        path.addLine(to: .init(x: -26, y: -20))
        path.addQuadCurve(to: .init(x: -17, y: -39), control: .init(x: -26, y: -38))
        path.addLine(to: .init(x: -4, y: -43))
        path.addLine(to: .init(x: -3, y: -48))
        path.addQuadCurve(to: .init(x: -6, y: -61), control: .init(x: -8, y: -53))
    }
}

#if DEBUG
    #Preview("Movement planes") {
        HStack(spacing: Space.xxl) {
            ForEach(MovementPlane.allCases, id: \.self) { plane in
                MovementPlaneIllustration(plane: plane)
                    .frame(width: 128, height: 144)
            }
        }
        .padding(Space.xxl)
        .contentCard()
        .padding(Space.gutter)
    }
#endif
