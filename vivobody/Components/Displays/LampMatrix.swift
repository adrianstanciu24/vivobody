//
//  LampMatrix.swift
//  vivobody
//
//  The optical field follows the model angle without invalidating the rest of Today.
//

import SwiftUI
import VivoKit

struct LampMatrix: View {
    let height: CGFloat
    let channels: [String: MuscleMapChannels]
    let warmth: Double
    let onShowDetails: () -> Void

    @State private var rotation = 0.31
    @State private var inspecting = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var phase
    @Environment(\.colorScheme) private var scheme

    private var bearing: String {
        let degrees = (Int((rotation * 180 / .pi).rounded()) % 360 + 360) % 360
        let aspect = ["Front", "R side", "Back", "L side", "Front"][(degrees + 45) / 90]
        return String(format: "%@  %03d°", aspect, degrees)
    }

    var body: some View {
        VStack(spacing: 5) {
            HStack {
                Text("Training map")
                Spacer()
                Text(bearing)
                    .tracking(0.35)
            }
            .instrumentCaption()
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .accessibilityHidden(true)

            ZStack(alignment: .bottomTrailing) {
                field
                RotatableBodyModel(renderHeight: height, channels: channels, initialAngle: 0.31,
                                   inspecting: inspecting, onRotation: { rotation = $0 })
                    .accessibilityElement()
                    .accessibilityLabel("Current training development body model")
                    .accessibilityValue("Muscle color reflects your recent training development")
                    .accessibilityHint("Opens a text summary for each muscle group")
                    .accessibilityAction { onShowDetails() }
                    .accessibilityAction(named: "Show muscle details", onShowDetails)
                Button {
                    Haptics.selection()
                    inspecting.toggle()
                } label: {
                    Image(systemName: inspecting ? "arrow.down.right.and.arrow.up.left" : "viewfinder")
                        .foregroundStyle(Ink.secondary)
                        .frame(width: Space.tapMin, height: Space.tapMin)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel(inspecting ? "Show full body" : "Inspect upper body")
                .padding(.trailing, Space.sm)
                .padding(.bottom, height * 0.05)
            }
            .frame(height: height)
            .padding(.horizontal, -Space.gutter)
        }
    }

    private var field: some View {
        let paused = reduceMotion || RotatableBodyModel.isStaticBodyForced || phase != .active
        let light = scheme == .light
        return GeometryReader { proxy in
            let size = proxy.size
            let scale = min(size.width / 402, size.height / 485)
            ZStack {
                Circle()
                    .fill(RadialGradient(colors: [Tint.primary.opacity(0.2), .clear], center: .center, startRadius: 0, endRadius: 182 * scale))
                    .frame(width: 364 * scale)
                    .offset(y: -37 * scale)
                TimelineView(.animation(minimumInterval: 1 / 30, paused: paused)) { time in
                    let t = paused ? 0 : time.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 200 * .pi)
                    Rectangle().fill(.white)
                        .colorEffect(ShaderLibrary.eclipse(.float2(size), .float(rotation), .float(t * 0.66),
                                                           .float(light ? 1 : 0), .float(inspecting ? 1 : 0)))
                }
                Canvas { context, size in
                    drawCalibration(&context, size: size)
                    if !inspecting {
                        context.translateBy(x: size.width / 2, y: size.height * 449 / 485)
                        context.scaleBy(x: scale, y: scale)
                        drawTurntable(&context)
                    }
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func drawCalibration(_ context: inout GraphicsContext, size: CGSize) {
        let center = size.width / 2
        let units = rotation * 36 / .pi
        for index in -24 ... 24 {
            let tick = index + Int(units.rounded())
            let x = center + 12 * (Double(tick) - units)
            guard x > Space.gutter, x < size.width - Space.gutter else { continue }
            let major = tick.isMultiple(of: 3)
            let length: CGFloat = tick.isMultiple(of: 9) ? 13 : major ? 9 : 5
            context.fill(Path(CGRect(x: x, y: 5, width: 0.9, height: length)),
                         with: .color(Ink.primary.opacity(major ? 0.48 : 0.25)))
        }
        var caret = Path()
        caret.addLines([.init(x: center - 4, y: 0), .init(x: center + 4, y: 0), .init(x: center, y: 6)])
        context.fill(caret, with: .color(Tint.primary))
        var corners = Path()
        for x in [Space.gutter, size.width - Space.gutter] {
            for y in [35, size.height - 14] where x < center || y < size.height / 2 {
                corners.addLines([.init(x: x + (x < center ? 12 : -12), y: y), .init(x: x, y: y),
                                  .init(x: x, y: y + (y < size.height / 2 ? 12 : -12))])
            }
        }
        context.stroke(corners, with: .color(Ink.secondary.opacity(0.55)), lineWidth: 0.75)
    }

    private func drawTurntable(_ context: inout GraphicsContext) {
        var floor = context
        floor.scaleBy(x: 1, y: 0.24)
        let rim = Path(ellipseIn: CGRect(x: -124, y: -124, width: 248, height: 248))
        floor.fill(rim, with: .radialGradient(Gradient(colors: [Tint.primary.opacity(0.14 + warmth * 0.13), .clear]), center: .zero, startRadius: 0, endRadius: 124))
        floor.stroke(rim, with: .color(Ink.secondary.opacity(0.4)), lineWidth: 1.5)
        floor.rotate(by: .radians(-rotation))
        for i in 0 ..< 100 {
            let length: CGFloat = i % 25 == 0 ? 8 : i % 5 == 0 ? 4 : 2
            floor.fill(Path(CGRect(x: 124 - length, y: 0, width: length, height: 0.8)), with: .color(Ink.secondary))
            floor.rotate(by: .degrees(3.6))
        }
        context.addFilter(.shadow(color: Tint.primary, radius: 4))
        context.fill(Path(ellipseIn: CGRect(x: -2, y: 28, width: 4, height: 4)), with: .color(Tint.primary))
    }
}
