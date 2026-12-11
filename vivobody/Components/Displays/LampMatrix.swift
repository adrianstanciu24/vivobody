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
//    • The halo also presses a well into the panel behind the figure only;
//      the panel around it stays flat. Lamps in the well sit farther back:
//      they are drawn smaller and closer together, so the rows and columns
//      converge behind the figure, and they glow in the halo's ember
//      instead of white. The lamps the well leaves come back up to the
//      flat, white field, so a turn reads as depth and not only as dimming.
//
//  The well moves with the figure, so both dot layers redraw while it
//  turns, at the 30fps the figure reports its rotation. Each row is filled
//  as a few paths to keep that redraw cheap.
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
            LampField(layer: .field, warmth: warmth, powerOnCount: powerOnCount, well: well)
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
        return LampField(layer: .halo, warmth: warmth, powerOnCount: powerOnCount, well: well)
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
    private var well: LampWell {
        LampWell(
            center: CGPoint(
                x: -Self.haloSway * renderHeight * CGFloat(sin(rotation)),
                y: Self.haloCenter * renderHeight
            ),
            radius: CGSize(
                width: Self.haloRadius.width * renderHeight,
                height: Self.haloRadius.height * renderHeight
            ),
            footprint: CGSize(
                width: Self.wellRadius.width * renderHeight,
                height: Self.wellRadius.height * renderHeight
            )
        )
    }

    private var haloMask: some View {
        let well = well
        return EllipticalGradient(
            stops: Self.haloStops,
            center: .center,
            startRadiusFraction: 0,
            endRadiusFraction: 0.5
        )
        .frame(
            width: 2 * LampWell.reach * well.radius.width,
            height: 2 * LampWell.reach * well.radius.height
        )
        .offset(
            x: well.center.x,
            y: well.center.y - LampWell.reach * well.radius.height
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

    /// The well is pressed only behind the figure, from the shoulders in
    /// across and from head to thigh down, so the panel around it stays
    /// flat. The halo's light reaches wider than the well.
    private static let wellRadius = CGSize(width: 0.15, height: 0.34)

    /// How far the halo slides at a quarter turn, as a share of the
    /// render height.
    private static let haloSway: CGFloat = 0.12

    /// The well's falloff, sampled into gradient stops.
    private static let haloStops: [Gradient.Stop] = (0 ... 10).map { step in
        let glow = LampWell.glow(atRadii: Double(LampWell.reach) * Double(step) / 10)
        return Gradient.Stop(color: .black.opacity(glow), location: Double(step) / 10)
    }
}

// MARK: - Well

/// Where the halo sits on the panel, and the well it presses into the
/// panel behind the figure. Both share the centre and the falloff's shape,
/// so the well moves with the light, but the well has its own, narrower
/// footprint. Lengths are in points; the centre is measured from the top
/// of the panel's centre axis.
private struct LampWell: Equatable {
    var center: CGPoint

    /// The halo's radii.
    var radius: CGSize

    /// The well's radii.
    var footprint: CGSize

    /// Where the falloff is cut to zero, in radii.
    static let reach: CGFloat = 1.7

    /// A Gaussian falloff, 1 at the centre.
    static func glow(atRadii distance: Double) -> Double {
        distance < Double(reach) ? exp(-1.6 * distance * distance) : 0
    }

    /// The largest value of distance × glow, reached near 0.56 radii. It
    /// bounds how far the well can pull a lamp toward its centre: that
    /// many footprint radii for each unit of sink.
    static let peakPull: CGFloat = 0.34

    /// 0–1 depth of the well below a point of the flat panel.
    func depth(at point: CGPoint) -> Double {
        let across = (point.x - center.x) / footprint.width
        let down = (point.y - center.y) / footprint.height
        return Self.glow(atRadii: Double((across * across + down * down).squareRoot()))
    }
}

// MARK: - Dot layer

/// One layer of dots, with its own power-on. It redraws during the
/// power-on and whenever the well moves, which is while the figure turns.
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

    var well: LampWell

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
            // The well pulls lamps toward its centre, so the grid is drawn
            // past the field's edges and the lamps pulled in fill the
            // margin. The fades in `envelope` hide the rest.
            let overscan = overscan
            var y = Self.topClearance - CGFloat(overscan) * Self.pitch
            while y < end + CGFloat(overscan) * Self.pitch {
                let position = (y - Self.topClearance) / (end - Self.topClearance)
                let level = level(ofRowAt: position, sweep: sweep)
                if level > 0 {
                    drawRow(at: y, level: level, overscan: overscan, in: context, size: size)
                }
                y += Self.pitch
            }
        }
    }

    /// How many lamps past each edge of the field the grid is drawn.
    private var overscan: Int {
        let pull = Self.sink * LampWell.peakPull * max(well.footprint.width, well.footprint.height)
        return Int((pull / Self.pitch).rounded(.up))
    }

    private func drawRow(
        at y: CGFloat,
        level: Double,
        overscan: Int,
        in context: GraphicsContext,
        size: CGSize
    ) {
        let midX = size.width / 2
        let columns = Int(midX / Self.pitch) + overscan
        // Neighbouring lamps of one brightness and tint share a path, so a
        // row costs a few fills instead of one per lamp.
        var run = Path()
        var runOpacity = 0.0
        var runTint = 0.0
        // One column rides the centre axis, so the field is symmetric
        // about the figure at every width.
        for column in -columns ... columns {
            let point = CGPoint(x: CGFloat(column) * Self.pitch, y: y)
            let depth = well.depth(at: point)
            let lamp = lampRect(onGridAt: point, depth: CGFloat(depth), midX: midX)
            // The fades apply where the lamp is drawn, not where it sits
            // on the grid, so the field keeps its edges however far the
            // well pulls the lamps.
            let extent = envelope(x: lamp.midX, y: lamp.midY, midX: midX, height: size.height)
            let tint = tint(atDepth: depth)
            let opacity = min(1, inkOpacity(tint: tint) * level * extent)
            guard opacity > 0.01 else { continue }
            if opacity != runOpacity || tint != runTint {
                fill(run, opacity: runOpacity, tint: runTint, in: context)
                run = Path()
                runOpacity = opacity
                runTint = tint
            }
            run.addEllipse(in: lamp)
        }
        fill(run, opacity: runOpacity, tint: runTint, in: context)
    }

    private func fill(_ lamps: Path, opacity: Double, tint: Double, in context: GraphicsContext) {
        guard !lamps.isEmpty else { return }
        context.fill(lamps, with: .color(ink(tint: tint).opacity(opacity)))
    }

    /// 0–1 share of full ember a lamp takes from sinking into the well.
    /// Lamps reach full ember a third of the way down, so the well's
    /// flank is ember too; the steps keep the number of fills per row
    /// small.
    private func tint(atDepth depth: Double) -> Double {
        let ramp = min(1, depth / Self.fullTintDepth)
        let eased = ramp * ramp * (3 - 2 * ramp)
        return (eased * Self.tintSteps).rounded() / Self.tintSteps
    }

    /// Projects one lamp from its place on the flat grid, measured from
    /// the top of the centre axis. The view is a perspective one from in
    /// front of the well's centre, so a lamp the well carries away from
    /// the viewer is drawn nearer that centre, and smaller.
    private func lampRect(onGridAt point: CGPoint, depth: CGFloat, midX: CGFloat) -> CGRect {
        let scale = 1 / (1 + Self.sink * depth)
        let x = midX + well.center.x + (point.x - well.center.x) * scale
        let y = well.center.y + (point.y - well.center.y) * scale
        let radius: CGFloat = switch layer {
        case .field: 0.8 * scale
        case .halo: Self.haloLampRadius.flat + (Self.haloLampRadius.deep - Self.haloLampRadius.flat) * depth
        }
        return CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)
    }

    /// Brightness of a row during power-on, as a multiple of its resting
    /// level. `position` runs 0–1 from the field's first row to its last,
    /// and past that range for the rows drawn beyond its edges. The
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
    ///
    /// The well's ember does not follow the warmth: the pushed-in lamps
    /// glow ember even with no training history, so the depth always
    /// reads. Outside the well, halo lamps keep the warmth's tint.
    private func ink(tint: Double) -> Color {
        let warmthEmber = layer == .halo ? 0.15 + 0.85 * heat : 0
        let ember = max(warmthEmber, tint)
        return colorScheme == .dark
            ? Color(.sRGB, red: 1.0, green: 1.0 - 0.38 * ember, blue: 1.0 - 0.70 * ember)
            : Color(.sRGB, red: 0.78 * ember, green: 0.33 * ember, blue: 0.06 * ember)
    }

    /// An ember lamp reads darker than a white one at the same opacity on
    /// the dark stage, so a field lamp gains opacity as it heats.
    private func inkOpacity(tint: Double) -> Double {
        let dark = colorScheme == .dark
        switch layer {
        case .field:
            return (dark ? 0.11 : 0.12) * (1 + Self.heatedFieldGain * tint)
        case .halo:
            return (dark ? 0.26 + 0.12 * heat : 0.18 + 0.10 * heat) / LampMatrix.haloRest
        }
    }

    private static let pitch: CGFloat = 12

    /// The depth of the well's floor, as a share of the viewing distance.
    private static let sink: CGFloat = 0.9

    private static let tintSteps = 8.0
    private static let fullTintDepth = 0.35
    private static let heatedFieldGain = 1.2

    /// A halo lamp's radius on the flat panel and on the well's floor. It
    /// shrinks less than the perspective alone asks, so the lamps on the
    /// floor stay large enough to carry the halo's light.
    private static let haloLampRadius: (flat: CGFloat, deep: CGFloat) = (1.8, 1.2)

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
