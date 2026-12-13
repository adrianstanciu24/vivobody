//
//  TodayJournalKit.swift
//  vivobody
//
//  The journal uses the stage's calibration marks as section boundaries,
//  leaving the page itself as the surface for the workout data.
//

import SwiftUI
import VivoKit

struct JournalHeading: View {
    let title: String
    let trailing: String?
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Space.sm))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: Space.sm))
        VStack(alignment: .leading, spacing: Space.md) {
            HStack(spacing: 0) {
                Rectangle().fill(Tint.primary).frame(width: 24, height: 2)
                Rectangle().fill(Ink.tertiary.opacity(0.48)).frame(height: 0.6)
            }
            .accessibilityHidden(true)

            layout {
                Text(title)
                    .font(.system(.headline, weight: .medium))
                    .foregroundStyle(Ink.primary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                    .layoutPriority(1)
                if !typeSize.isAccessibilitySize {
                    Spacer(minLength: 0)
                }
                if let trailing {
                    Text(trailing)
                        .instrumentCaption()
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}

struct JournalFibers: View {
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        let dark = scheme == .dark
        Canvas { context, size in
            let width = size.width
            let height = size.height
            context.blendMode = dark ? .plusLighter : .multiply
            for strand in 0 ..< 76 {
                let t = Double(strand) / 75
                let phase = 2 * Double.pi * t
                var path = Path()
                path.move(to: .init(x: 0, y: height * (0.42 + 0.14 * cos(phase))))
                path.addCurve(
                    to: .init(x: width, y: height * (0.48 + 0.24 * sin(phase))),
                    control1: .init(x: width * 0.44, y: height * (1.28 - 0.52 * sin(phase))),
                    control2: .init(x: width * (0.61 + 0.14 * cos(phase)), y: height * (-0.24 + 0.53 * cos(phase)))
                )
                let ink = dark
                    ? Color(red: 1, green: 0.24 + 0.29 * t, blue: 0.07)
                    : Color(red: 0.72, green: 0.23, blue: 0.04)
                context.stroke(path, with: .color(ink.opacity(0.20 + 0.24 * t)), lineWidth: 0.65)
            }
        }
        .frame(height: 104)
        .mask {
            LinearGradient(stops: [
                .init(color: .clear, location: 0),
                .init(color: .black, location: 0.66),
                .init(color: .black, location: 0.78),
                .init(color: .clear, location: 1)
            ], startPoint: .leading, endPoint: .trailing)
        }
        .opacity(contrast == .increased ? 0.32 : 1)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

struct JournalSetTape: View {
    let groups: [Int]

    var body: some View {
        Canvas { context, size in
            let count = groups.reduce(0, +)
            guard count > 0 else { return }
            let pitch = size.width / CGFloat(count)
            let gap = min(2, pitch * 0.13)
            var x: CGFloat = 0
            for group in groups {
                for set in 0 ..< group {
                    let inset = set == group - 1 ? min(pitch * 0.32, 6) : gap
                    let rect = CGRect(x: x, y: 0, width: pitch - inset, height: size.height)
                    let intensity = 0.35 + 0.65 * Double(set + 1) / Double(group)
                    context.fill(Path(rect), with: .color(Tint.primary.opacity(intensity)))
                    x += pitch
                }
            }
        }
        .frame(height: 5)
        .accessibilityHidden(true)
    }
}
