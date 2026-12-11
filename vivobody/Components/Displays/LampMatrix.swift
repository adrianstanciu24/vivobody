//
//  LampMatrix.swift
//  vivobody
//
//  The backdrop behind the Today figure: small lamps on a fixed pitch with a
//  warm halo behind the torso, so the figure stands in front of a lit panel
//  instead of floating on the bare page. The light stays in discrete dots,
//  never a gradient wash (see PanelKit for the no-skeuomorphism rule), and it
//  behaves like a device:
//
//    • The halo is a lamp behind the figure's back. It slides out to one
//      side as the figure turns, and warms with the same forgeWarmth the
//      turntable glows at; with no training history it stays near neutral.
//    • The matrix powers on row by row when it appears. Each row overdrives
//      and settles, the way an LEDLamp lights.
//    • New training landing on the figure surges the halo while the muscle
//      tint blooms in.
//
//  Each dot layer runs its own power-on and takes no rotation, so a turn
//  only moves the halo's mask. A spinning figure never redraws a dot; the
//  dots redraw only during the one-second power-on.
//

import SwiftUI

struct LampMatrix: View {
    /// The figure's render height. The halo is placed from it, by the same
    /// camera maths that place the turntable.
    var renderHeight: CGFloat

    /// forgeWarmth (0–1): tints the halo toward ember and lifts it.
    var warmth: Double

    /// Model rotation about the vertical axis, radians.
    var rotation: Double

    /// The figure's muscle tint. A change means new training landed on it.
    var channels: [String: MuscleMapChannels]

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var powerOnCount = 0

    /// Scenario runs pin the figure for stable screenshots; the matrix
    /// holds its resting state with it.
    private var isMotionAllowed: Bool {
        !reduceMotion && !RotatableBodyModel.isStaticBodyForced
    }

    var body: some View {
        ZStack {
            LampField(layer: .field, warmth: warmth, powerOnCount: powerOnCount)
            halo
        }
        .onAppear {
            if isMotionAllowed {
                powerOnCount += 1
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// The halo dots, shown through a soft elliptical mask. The dots are
    /// drawn brighter than they rest, so the surge has room to rise.
    private var halo: some View {
        let rest = Self.haloRest
        let headroom = isMotionAllowed ? 1 - rest : 0
        return LampField(layer: .halo, warmth: warmth, powerOnCount: powerOnCount)
            .mask(alignment: .top) { haloMask }
            .keyframeAnimator(initialValue: 0.0, trigger: channels) { halo, surge in
                halo.opacity(rest + headroom * surge)
            } keyframes: { _ in
                KeyframeTrack {
                    CubicKeyframe(1.0, duration: 0.25)
                    CubicKeyframe(0.0, duration: RotatableBodyModel.tintTransition)
                }
            }
    }

    /// A positive turn carries the figure's front toward +X, so the lamp
    /// behind its back comes out on the other side.
    private var haloMask: some View {
        let radius = Self.haloRadius
        return EllipticalGradient(
            stops: Self.haloStops,
            center: .center,
            startRadiusFraction: 0,
            endRadiusFraction: 0.5
        )
        .frame(
            width: 2 * Self.haloReach * radius.width * renderHeight,
            height: 2 * Self.haloReach * radius.height * renderHeight
        )
        .offset(
            x: -Self.haloSway * renderHeight * CGFloat(sin(rotation)),
            y: (Self.haloCenter - Self.haloReach * radius.height) * renderHeight
        )
    }

    static let powerOnDuration: TimeInterval = 1.0

    /// The halo's resting share of its drawn brightness.
    static let haloRest = 0.625

    /// The figure's torso sits near 0.36 of the render height (see the
    /// camera maths on `StagedBodyModel`). The halo reaches past the arms
    /// across and from head to knee down, so its light stays visible
    /// around the silhouette instead of hiding behind the torso.
    private static let haloCenter: CGFloat = 0.36
    private static let haloRadius = CGSize(width: 0.36, height: 0.46)

    /// How far the halo slides at a quarter turn, as a share of the
    /// render height.
    private static let haloSway: CGFloat = 0.12

    /// Where the falloff is cut to zero, in halo radii.
    private static let haloReach: CGFloat = 1.7

    /// A Gaussian falloff, sampled into gradient stops.
    private static let haloStops: [Gradient.Stop] = (0 ... 10).map { step in
        let distance = Double(haloReach) * Double(step) / 10
        let glow = step == 10 ? 0 : exp(-1.6 * distance * distance)
        return Gradient.Stop(color: .black.opacity(glow), location: Double(step) / 10)
    }
}

// MARK: - Dot layer

/// One layer of dots, with its own power-on. Its inputs change only with
/// the appearance, the warmth, or a new power-on, and it runs the sweep
/// itself, so nothing here depends on the figure's rotation.
private struct LampField: View {
    enum Layer {
        /// The dim dots that cover the whole stage.
        case field
        /// The larger, warmer dots the halo mask reveals.
        case halo
    }

    var layer: Layer
    var warmth: Double

    /// Each increment replays the power-on.
    var powerOnCount: Int

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        KeyframeAnimator(initialValue: 1.0, trigger: powerOnCount) { sweep in
            dots(sweep: sweep)
        } keyframes: { _ in
            KeyframeTrack {
                MoveKeyframe(0.0)
                LinearKeyframe(1.0, duration: LampMatrix.powerOnDuration)
            }
        }
    }

    /// `sweep` is the power-on progress, 0–1. At 1 every row rests at its
    /// lit level.
    private func dots(sweep: Double) -> some View {
        Canvas { context, size in
            guard size.width > 0, size.height > 0 else { return }
            let end = size.height * Self.fieldEnd
            var y = Self.topClearance
            while y < end {
                let position = (y - Self.topClearance) / (end - Self.topClearance)
                let level = level(ofRowAt: position, sweep: sweep)
                if level > 0 {
                    drawRow(at: y, level: level, in: context, size: size)
                }
                y += Self.pitch
            }
        }
    }

    private func drawRow(at y: CGFloat, level: Double, in context: GraphicsContext, size: CGSize) {
        let midX = size.width / 2
        let radius: CGFloat = layer == .halo ? 1.3 : 0.8
        let columns = Int(midX / Self.pitch)
        // One column rides the centre axis, so the field is symmetric
        // about the figure at every width.
        for column in -columns ... columns {
            let x = midX + CGFloat(column) * Self.pitch
            let opacity = min(1, inkOpacity * level * envelope(x: x, y: y, midX: midX, height: size.height))
            guard opacity > 0.01 else { continue }
            context.fill(
                Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)),
                with: .color(ink.opacity(opacity))
            )
        }
    }

    /// Brightness of a row during power-on, as a multiple of its resting
    /// level. `position` runs 0–1 from the first row to the last. The
    /// front travels down for the first part of the sweep; a row snaps on
    /// as the front passes it, overdriven, then decays to rest.
    private func level(ofRowAt position: Double, sweep: Double) -> Double {
        guard sweep < 1 else { return 1 }
        let age = sweep - position * Self.travelShare
        guard age >= 0 else { return 0 }
        return 1 + Self.overdrive * exp(-age / Self.overdriveDecay)
    }

    /// 0–1 extent of the field: it fades in below the dial, out above the
    /// turntable, and out to the sides of a host much wider than the
    /// figure, so it never ends on a hard edge inside a pane.
    private func envelope(x: CGFloat, y: CGFloat, midX: CGFloat, height: CGFloat) -> Double {
        let top = (y - Self.topClearance + Self.pitch) / (Self.pitch * 3)
        let bottom = (Self.fieldEnd * height - y) / ((Self.fieldEnd - Self.fieldFadeStart) * height)
        let side = (0.62 * height - abs(x - midX)) / (0.12 * height)
        return Double(min(1, max(0, min(top, bottom, side))))
    }

    private var heat: Double {
        min(1, max(0, warmth))
    }

    /// On the dark stage a lamp is white ink that heats toward orange; on
    /// the light page it is black ink that deepens toward a burnt ember,
    /// the same split the figure's own flush makes.
    private var ink: Color {
        let ember = layer == .halo ? 0.15 + 0.85 * heat : 0
        return colorScheme == .dark
            ? Color(.sRGB, red: 1.0, green: 1.0 - 0.38 * ember, blue: 1.0 - 0.70 * ember)
            : Color(.sRGB, red: 0.78 * ember, green: 0.33 * ember, blue: 0.06 * ember)
    }

    private var inkOpacity: Double {
        let dark = colorScheme == .dark
        switch layer {
        case .field:
            return dark ? 0.11 : 0.12
        case .halo:
            return (dark ? 0.26 + 0.12 * heat : 0.18 + 0.10 * heat) / LampMatrix.haloRest
        }
    }

    private static let pitch: CGFloat = 12

    /// Keeps the first row clear of the facing dial and its legend, which
    /// are printed along the top edge of the same frame.
    private static let topClearance: CGFloat = 44

    /// The field stops above the turntable, whose far rim sits near 0.89
    /// of the render height, so the dots never print through its ticks.
    private static let fieldEnd: CGFloat = 0.89
    private static let fieldFadeStart: CGFloat = 0.78

    /// The share of the power-on the front spends travelling down. The
    /// rest lets the last rows decay.
    private static let travelShare = 0.55
    private static let overdrive = 0.9
    private static let overdriveDecay = 0.12
}

#Preview("Lamp matrix") {
    ZStack {
        Color.black.ignoresSafeArea()
        LampMatrix(renderHeight: 640, warmth: 0.8, rotation: 0.6, channels: [:])
            .frame(height: 640)
    }
    .preferredColorScheme(.dark)
}
