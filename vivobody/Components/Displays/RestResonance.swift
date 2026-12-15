//
//  RestResonance.swift
//  vivobody
//
//  The breathing field redraws independently of the one-second rest timer.
//

import SwiftUI
import VivoKit

struct RestResonance: View {
    let remaining: Double
    let finalSeconds: Bool
    let pull: CGFloat
    let impulse: Date?
    @Environment(\.scenePhase) private var phase
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let paused = reduceMotion || phase != .active
        let light = scheme == .light
        TimelineView(.animation(minimumInterval: 1 / 30, paused: paused)) { time in
            let t = paused ? 0 : time.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 200 * .pi)
            let age = impulse.map { max(0, time.date.timeIntervalSince($0)) } ?? 10
            let shift = 3 - 3 * cos(t * 0.98) + (paused ? 0 : 13 * exp(-age * 4) - pull * 0.16)
            Canvas(opaque: true, rendersAsynchronously: true) { context, size in
                context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Surface.instrument))
                let scale = min(size.width, size.height) / 402
                context.translateBy(x: size.width / 2, y: size.height / 2)
                context.scaleBy(x: scale, y: scale)
                Self.dial(&context, amount: remaining)
                context.blendMode = light ? .multiply : .plusLighter
                Self.threads(&context, t: t, shift: shift, light: light, finalSeconds: finalSeconds)
                Self.specks(&context, t: t, shift: shift)
            }
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }

    private static func dial(_ context: inout GraphicsContext, amount: Double) {
        var ticks = context
        for i in 0 ..< 120 {
            let major = i % 10 == 0
            let opacity = Double(i) / 120 < amount ? (major ? 0.74 : 0.42) : 0.16
            ticks.fill(Path(CGRect(x: -0.5, y: -186, width: major ? 1.1 : 0.85, height: major ? 9 : 3)),
                       with: .color(Ink.primary.opacity(opacity)))
            ticks.rotate(by: .degrees(3))
        }
        var lamp = context
        lamp.rotate(by: .degrees(360 * amount))
        lamp.translateBy(x: 0, y: -186)
        lamp.fill(Path(ellipseIn: CGRect(x: -14, y: -14, width: 28, height: 28)),
                  with: .radialGradient(Gradient(colors: [Tint.primary.opacity(0.56), .clear]), center: .zero, startRadius: 0, endRadius: 14))
        lamp.fill(Path(ellipseIn: CGRect(x: -3.3, y: -3.3, width: 6.6, height: 6.6)), with: .color(Tint.primary))
    }

    private struct Sample {
        let angle: Double
        let x: Double
        let y: Double
        let base: Double
        let warp: Double
        let harmonic: Double
    }

    private static func threads(_ context: inout GraphicsContext, t: Double, shift: Double, light: Bool, finalSeconds: Bool) {
        // All filaments share the same angular samples and breathing envelope.
        let tau = 2 * Double.pi
        let samples: [Sample] = (0 ..< 350).map { index in
            let a = tau * Double(index) / 350
            let base = 131 + shift + 12 * sin(3 * a + 0.52 * t) + 6 * sin(5 * a - t * 0.3)
            return Sample(angle: a, x: cos(a), y: sin(a), base: base, warp: 3 * a + t * 0.22, harmonic: 5 * a + t * 0.37)
        }
        var points = [CGPoint](repeating: .zero, count: samples.count)
        for j in 0 ..< 64 {
            let q = Double(j) * tau / 63
            let k = 0.5 + 0.5 * cos(q + t * 0.35)
            for (i, sample) in samples.enumerated() {
                let v = sample.angle + 0.19 * sin(sample.warp + q * 0.37)
                let wave = 17 * cos(2 * v + q + 0.51 * t) + 9 * sin(q - 4 * v + 0.29 * t)
                let radius = min(179, max(104, sample.base + wave + 7 * cos(q + sample.harmonic)))
                points[i] = CGPoint(x: sample.x * radius, y: sample.y * radius)
            }
            var path = Path()
            path.addLines(points)
            path.closeSubpath()
            let filament = j.isMultiple(of: 9)
            let ink = light
                ? Color(red: 0.675, green: 0.22, blue: 0.027, opacity: 0.22 + k * 0.28)
                : Color(red: 1, green: 0.2 + 0.34 * k, blue: 0.05, opacity: 0.23 + 0.33 * k)
            let highlight = finalSeconds ? Tint.primaryText : Ink.training.opacity(0.42)
            context.stroke(path, with: .color(filament ? highlight : ink), lineWidth: filament ? 0.95 : 0.4 + 0.36 * k)
        }
    }

    private static func specks(_ context: inout GraphicsContext, t: Double, shift: Double) {
        var dust = Path()
        for i in 0 ..< 1300 {
            let a = 2 * Double.pi * Double(i) / 1300
            let phase = 13.711 * Double(i) + t * 0.35
            let drift = 21 * sin(phase) + 9 * sin(a * 5 + 0.4 * t) + 10 * cos(a * 3 - t * 0.49)
            let radius = 136 + shift + drift + 9 * sin(2.3 * phase)
            let r = i % 16 == 0 ? 0.85 : 0.42
            dust.addEllipse(in: CGRect(x: radius * cos(a) - r, y: radius * sin(a) - r, width: 2 * r, height: 2 * r))
        }
        context.fill(dust, with: .color(Tint.primaryText.opacity(0.48)))
    }
}
