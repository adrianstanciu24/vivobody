//
//  SignatureWidget.swift
//  vivobodyWidgets
//
//  The Training Signature widget — small family only. Lets the
//  all-time training-identity bloom fill the tile without duplicating
//  the labels and supporting reads owned by Insights.
//

import SwiftUI
import VivoKit
import WidgetKit

struct SignatureWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(
            kind: WidgetShared.signatureKind,
            provider: SnapshotProvider(
                key: WidgetShared.signatureSnapshotKey,
                galleryPlaceholder: SignatureSnapshot.placeholder,
                empty: SignatureSnapshot.empty,
                refreshInterval: 24 * 60 * 60
            )
        ) { entry in
            SignatureWidgetView(snapshot: entry.snapshot)
        }
        .configurationDisplayName("Training Shape")
        .description("Your all-time training distribution as a six-petal mark.")
        .supportedFamilies([.systemSmall])
        .contentMarginsDisabled()
    }
}

struct SignatureWidgetView: View {
    let snapshot: SignatureSnapshot

    var body: some View {
        small
            .widgetProLocked("Training Shape")
            .widgetURL(WidgetEntitlement.url("vivobody://insights"))
            .widgetAppearanceBackground()
    }

    private var small: some View {
        VStack(alignment: .leading, spacing: 0) {
            WidgetCardHeader(title: "Training shape", timeframe: "all time", titleFont: Typography.caption.weight(.semibold))
                .padding([.horizontal, .top], Space.md)
            if snapshot.hasSignature {
                SignatureEmblem(snapshot: snapshot)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                Text(snapshot.verdictLine)
                    .font(Typography.body)
                    .foregroundStyle(Ink.secondary)
                    .lineLimit(3)
                    .padding(Space.md)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
        }
    }
}

struct SignatureEmblem: View {
    let snapshot: SignatureSnapshot
    @Environment(\.widgetRenderingMode) private var renderingMode

    /// One petal's precomputed placement, shared by the bloom, body,
    /// and core-spill passes so the widget draws the same light
    /// architecture as the app without recomputing geometry.
    private struct PlacedPetal {
        let petal: SignaturePetalSnapshot
        let angle: Double
        let opacity: Double
        let hueShift: Double
        let isDominant: Bool
        let shape: SignatureEmblemTuning.PetalShape
        let placedOutline: Path
    }

    var body: some View {
        Canvas { context, size in
            draw(in: &context, size: size)
        }
        .widgetAccentable()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilitySummary)
    }

    private var accessibilitySummary: String {
        let shares = snapshot.petals.map { petal in
            "\(petal.group) \(Int((petal.volumeShare * 100).rounded())) percent"
        }.joined(separator: ", ")
        return "Training shape. All-time distribution: \(shares). \(snapshot.verdictLine)"
    }

    /// Vibrant rendering skips every atmospheric and light pass because
    /// the system material owns the canvas and controls contrast there.
    private var drawsLight: Bool {
        renderingMode != .vibrant
    }

    private func draw(in context: inout GraphicsContext, size: CGSize) {
        guard !snapshot.petals.isEmpty else { return }
        let center = CGPoint(x: size.width / 2, y: size.height / 2)
        let radius = min(size.width, size.height) / 2

        if drawsLight {
            SignatureEmblemGuides.drawAtmosphere(in: &context, center: center, radius: radius)
        }
        SignatureEmblemGuides.drawRing(in: &context, center: center, radius: radius)
        drawSpokes(in: &context, center: center, radius: radius)
        SignatureEmblemGuides.drawEqualShareGhost(
            in: &context,
            center: center,
            radius: radius,
            count: snapshot.petals.count
        )
        if drawsLight {
            SignatureEmblemGuides.drawAmbientEmber(in: &context, center: center, radius: radius)
        }

        let placed = placedPetals(center: center, radius: radius)
        if drawsLight {
            drawBloom(in: &context, placed: placed, radius: radius)
        }
        drawBodies(in: &context, placed: placed, center: center)
        if drawsLight {
            drawCoreSpill(in: &context, placed: placed, center: center, radius: radius)
        }
        drawCore(in: &context, center: center)
    }

    private func petalAngle(index: Int) -> Double {
        (Double(index) / Double(snapshot.petals.count)) * 2 * .pi - .pi / 2
    }

    private func drawSpokes(in context: inout GraphicsContext, center: CGPoint, radius: CGFloat) {
        let ring = radius * SignatureEmblemTuning.ringFraction
        let inner = radius * SignatureEmblemTuning.spokeInnerFraction
        for (index, petal) in snapshot.petals.enumerated() {
            let angle = petalAngle(index: index)
            let dominant = petal.group == snapshot.dominantGroup
            var spoke = Path()
            spoke.move(to: CGPoint(x: center.x + cos(angle) * inner, y: center.y + sin(angle) * inner))
            spoke.addLine(to: CGPoint(x: center.x + cos(angle) * ring, y: center.y + sin(angle) * ring))
            context.stroke(spoke, with: .color(spokeColor(isDominant: dominant)), lineWidth: 1)
        }
    }

    /// The ambient ember — the same warmth the app's bloom sits in.
    private func placedPetals(center: CGPoint, radius: CGFloat) -> [PlacedPetal] {
        let count = snapshot.petals.count
        return snapshot.petals.enumerated().map { index, petal in
            let angle = petalAngle(index: index)
            let length = radius * SignatureEmblemTuning.reachFraction(
                volumeShare: petal.volumeShare
            )
            let halfWidth = SignatureEmblemTuning.halfWidth(
                volumeShare: petal.volumeShare,
                length: length,
                radius: radius
            )
            let dominant = petal.group == snapshot.dominantGroup
            let opacity = SignatureEmblemTuning.petalOpacity(
                volumeShare: petal.volumeShare,
                isDominant: dominant
            )
            let shape = SignatureEmblemTuning.petalShape(length: length, halfWidth: halfWidth)
            var transform = CGAffineTransform(translationX: center.x, y: center.y)
            transform = transform.rotated(by: angle)
            return PlacedPetal(
                petal: petal,
                angle: angle,
                opacity: opacity,
                hueShift: SignatureEmblemTuning.hueShift(index: index, count: count),
                isDominant: dominant,
                shape: shape,
                placedOutline: shape.outline.applying(transform)
            )
        }
    }

    /// The halo each petal throws on the dark, the dominant petal
    /// boosted — same light lead as the app's emblem.
    private func drawBloom(in context: inout GraphicsContext, placed: [PlacedPetal], radius: CGFloat) {
        context.drawLayer { bloom in
            bloom.addFilter(.blur(radius: radius * SignatureEmblemTuning.bloomRadiusFraction))
            for item in placed {
                let strength = item.opacity * SignatureEmblemTuning.bloomOpacity
                bloom.fill(
                    item.placedOutline,
                    with: .color(SignatureEmblemTuning.petalGold(hueShift: item.hueShift).opacity(strength))
                )
                if item.isDominant {
                    bloom.fill(
                        item.placedOutline,
                        with: .color(Tint.primary.opacity(strength * SignatureEmblemTuning.dominantHaloBoost))
                    )
                }
            }
        }
    }

    private func drawBodies(in context: inout GraphicsContext, placed: [PlacedPetal], center: CGPoint) {
        for item in placed {
            var petalContext = context
            petalContext.translateBy(x: center.x, y: center.y)
            petalContext.rotate(by: .radians(item.angle))
            if renderingMode == .vibrant {
                drawVibrantBody(in: &petalContext, item: item)
            } else {
                drawFullColorBody(in: &petalContext, item: item)
            }
        }
    }

    private func drawVibrantBody(in context: inout GraphicsContext, item: PlacedPetal) {
        let opacity = item.opacity
        context.fill(
            item.shape.outline,
            with: .linearGradient(
                Gradient(stops: [
                    .init(color: petalColor(opacity: opacity), location: 0),
                    .init(
                        color: petalColor(
                            opacity: opacity * SignatureEmblemTuning.burnMidScale
                        ),
                        location: SignatureEmblemTuning.burnMidLocation
                    ),
                    .init(
                        color: petalColor(
                            opacity: opacity * SignatureEmblemTuning.burnTipScale
                        ),
                        location: 1
                    ),
                ]),
                startPoint: .zero,
                endPoint: item.shape.tip
            )
        )
    }

    private func drawFullColorBody(in context: inout GraphicsContext, item: PlacedPetal) {
        let opacity = item.opacity
        let hueShift = item.hueShift
        let shape = item.shape
        context.fill(
            shape.outline,
            with: .linearGradient(
                SignatureEmblemTuning.foldGradient(
                    opacity: opacity,
                    hueShift: hueShift
                ),
                startPoint: .zero,
                endPoint: shape.tip
            )
        )
        context.fill(
            shape.blade,
            with: .linearGradient(
                SignatureEmblemTuning.burnGradient(
                    opacity: opacity,
                    hueShift: hueShift
                ),
                startPoint: .zero,
                endPoint: shape.tip
            )
        )
        context.stroke(
            shape.crease,
            with: .color(
                Color.black.opacity(
                    SignatureEmblemTuning.creaseOpacity * opacity
                )
            ),
            lineWidth: 0.7
        )
        context.stroke(
            shape.leadingEdge,
            with: .linearGradient(
                SignatureEmblemTuning.rimGradient(
                    opacity: opacity,
                    hueShift: hueShift
                ),
                startPoint: .zero,
                endPoint: shape.tip
            ),
            lineWidth: SignatureEmblemTuning.rimLineWidth
        )
    }

    /// The core's orange light landing on the petal roots, clipped to
    /// the bodies without additive colour shifts.
    private func drawCoreSpill(
        in context: inout GraphicsContext,
        placed: [PlacedPetal],
        center: CGPoint,
        radius: CGFloat
    ) {
        var spill = context
        var bodies = Path()
        for item in placed {
            bodies.addPath(item.placedOutline)
        }
        spill.clip(to: bodies)
        let spillR = radius * SignatureEmblemTuning.coreSpillFraction
        spill.fill(
            Path(ellipseIn: CGRect(
                x: center.x - spillR,
                y: center.y - spillR,
                width: spillR * 2,
                height: spillR * 2
            )),
            with: .radialGradient(
                SignatureEmblemTuning.coreSpillGradient(
                    strength: 0.55
                ),
                center: center,
                startRadius: 0,
                endRadius: spillR
            )
        )
    }

    private func drawCore(in context: inout GraphicsContext, center: CGPoint) {
        let contact = CGRect(x: center.x - 6, y: center.y - 6, width: 12, height: 12)
        context.fill(Path(ellipseIn: contact), with: .color(.black.opacity(0.35)))
        let core = CGRect(x: center.x - 4, y: center.y - 4, width: 8, height: 8)
        context.fill(
            Path(ellipseIn: core),
            with: renderingMode == .vibrant
                ? .color(.white)
                : .radialGradient(
                    Gradient(stops: [
                        .init(
                            color: SignatureEmblemTuning.petalHot(hueShift: 0.5),
                            location: 0
                        ),
                        .init(color: Tint.primary, location: 0.58),
                        .init(
                            color: SignatureEmblemTuning.petalEmber(hueShift: 0.5),
                            location: 1
                        ),
                    ]),
                    center: center,
                    startRadius: 0,
                    endRadius: 4
                )
        )
    }

    private func petalColor(opacity: Double) -> Color {
        renderingMode == .vibrant ? .white.opacity(opacity) : Tint.primary.opacity(opacity)
    }

    private func spokeColor(isDominant: Bool) -> Color {
        if renderingMode == .vibrant {
            return .white.opacity(isDominant ? 0.45 : 0.10)
        }
        return isDominant ? Tint.primary.opacity(0.45) : Ink.primary.opacity(0.05)
    }
}
