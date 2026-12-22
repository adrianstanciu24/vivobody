//
//  SettingsPrintHeader.swift
//  vivobody
//
//  The two live readings flank the overprint instead of duplicating controls.
//

import SwiftUI
import VivoKit

struct SettingsPrintHeader: View {
    let unit: WeightUnit
    let rest: Int
    /// Spans a wide window so the readings meet the edges of the columns below.
    let fillsWidth: Bool
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        VStack(spacing: 0) {
            Text("SETTINGS")
                .font(.system(size: fillsWidth ? 186 : 106, weight: .bold))
                .tracking(fillsWidth ? -6.5 : -3.7)
                .lineLimit(1)
                .minimumScaleFactor(0.35)
                .fixedSize(horizontal: false, vertical: fillsWidth)
                .frame(height: fillsWidth ? 150 : nil)
                .accessibilityLabel("Settings")
                .accessibilityAddTraits(.isHeader)
            ZStack(alignment: .bottom) {
                coil
                    .frame(height: fillsWidth ? 116 : 138)
                    .accessibilityHidden(true)
                HStack(alignment: .bottom) {
                    reading("WEIGHT", unit.rawValue.uppercased(), alignment: .leading)
                    Spacer()
                    reading("REST", "\(rest)S", alignment: .trailing)
                }
                .accessibilityHidden(true)
            }
            .padding(.top, -7)
        }
        .frame(maxWidth: fillsWidth ? .infinity : 540)
        .padding(.horizontal, Space.gutter)
        .padding(.bottom, Space.lg)
        .frame(maxWidth: .infinity)
        .foregroundStyle(.black)
        .background {
            ZStack {
                Color(red: 1, green: contrast == .increased ? 0.35 : 0.14, blue: 0.06)
                PrintGrain()
            }
            .padding(.top, -180)
        }
    }

    private func reading(_ label: String, _ value: String, alignment: HorizontalAlignment) -> some View {
        VStack(alignment: alignment, spacing: 0) {
            Text(label).font(.system(size: 11, weight: .bold, design: .monospaced))
            Text(value).font(.system(size: 38, weight: .bold)).tracking(-2.1)
                .lineLimit(1).minimumScaleFactor(0.55)
        }
        .frame(maxWidth: 92, alignment: Alignment(horizontal: alignment, vertical: .bottom))
    }

    private var coil: some View {
        Canvas { context, size in
            let radius = min(size.width * 0.22, size.height * 0.5)
            context.translateBy(x: size.width / 2, y: size.height / 2)
            context.scaleBy(x: 1.08, y: 0.94)
            context.rotate(by: .degrees(-19))
            var path = Path()
            for step in 0 ... 840 {
                let angle = Double(step) * .pi / 420
                let orbit = radius * 0.49
                let x = orbit * (cos(angle) - cos(8 * angle))
                let y = orbit * (sin(angle) - sin(8 * angle))
                let point = CGPoint(x: x, y: y)
                if step == 0 {
                    path.move(to: point)
                } else {
                    path.addLine(to: point)
                }
            }
            context.stroke(path, with: .color(.black), style: StrokeStyle(lineWidth: radius * 0.078, lineJoin: .round))
        }
    }
}
