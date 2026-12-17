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
    let impulse: Date?
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    #if DEBUG
        private static let thermal = ProcessInfo.processInfo.arguments.contains("--rest-thermal")
    #else
        private static let thermal = false
    #endif

    var body: some View {
        let paused = reduceMotion || phase != .active
        TimelineView(.animation(minimumInterval: 1 / 30, paused: paused)) { time in
            let t = paused ? 0 : time.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 200 * .pi)
            let age = impulse.map { max(0, time.date.timeIntervalSince($0)) } ?? 10
            let pulse = paused ? 0 : 0.18 * exp(-age * 4)
            Canvas(opaque: true, rendersAsynchronously: true) { context, size in
                context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Surface.instrument))
                if !Self.thermal {
                    drawScale(in: &context, size: size)
                }
                drawSignal(in: &context, size: size, time: t, pulse: pulse)
            }
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }

    private func drawScale(in context: inout GraphicsContext, size: CGSize) {
        var grid = Path()
        for i in 0 ... 80 {
            let x = size.width * Double(i) / 80
            let major = i.isMultiple(of: 10)
            let height = major ? 8.0 : 3.0
            let ink = Double(i) / 80 <= remaining ? Ink.primary.opacity(major ? 0.65 : 0.32) : Ink.tertiary.opacity(0.35)
            context.fill(Path(CGRect(x: x, y: size.height - height, width: 1, height: height)), with: .color(ink))
            if major {
                for y in stride(from: 0.0, to: size.height - 12, by: 6) {
                    grid.addRect(CGRect(x: x, y: y, width: 1, height: 1))
                }
            }
        }
        context.fill(grid, with: .color(Ink.secondary.opacity(0.36)))
        context.fill(Path(CGRect(x: (size.width - 2) * remaining, y: size.height - 14, width: 2, height: 14)),
                     with: .color(Tint.primaryText))
    }

    private func drawSignal(in context: inout GraphicsContext, size: CGSize, time: Double, pulse: Double) {
        let thermal = Self.thermal
        let amplitude = min(1, max(0, sqrt(remaining) + pulse))
        let samples = 240
        var points = [CGPoint](repeating: .zero, count: samples + 1)
        let strands = thermal ? 60 : 32
        context.blendMode = .plusLighter
        for j in 0 ..< strands {
            let q = Double(j) / Double(strands - 1)
            let offset = q - 0.5
            for i in 0 ... samples {
                let x = Double(i) / Double(samples)
                let y: Double
                if thermal {
                    let ridge = sin(6 * x + 0.6 * time + 2 * q)
                    let fold = cos(10 * x - 0.4 * time - 4 * q)
                    y = 0.81 - 0.63 * x + 0.45 * offset + amplitude * (0.17 * ridge + 0.12 * fold)
                } else {
                    let envelope = exp(-14 * pow(x - 0.5, 2))
                    let wave = sin(19 * x - 1.2 * time + 4 * offset)
                    let carrier = cos(9 * x + 0.7 * time - 3 * offset)
                    y = 0.45 + amplitude * envelope * (0.31 * wave + 0.11 * carrier)
                }
                points[i] = CGPoint(x: x * size.width, y: y * size.height)
            }
            var path = Path()
            path.addLines(points)
            let heat = 1 - abs(offset) * 2
            let ink = Color(red: 1, green: 0.18 + heat * 0.32, blue: 0.04)
            let highlight = j.isMultiple(of: 11)
            let color = highlight ? (finalSeconds ? Tint.primaryText : Ink.training.opacity(0.48)) : ink.opacity(0.45 + heat * 0.3)
            context.stroke(path, with: .color(color), lineWidth: highlight ? 0.85 : 0.6)
        }
    }
}
