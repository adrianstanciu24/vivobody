//
//  SignatureEmblemGuides.swift
//  VivoKit
//
//  The Training Signature's non-data passes — atmosphere, ambient ember,
//  ring, and equal-share ghost bloom — drawn once for both the app emblem
//  and the widget so their reference marks cannot drift.
//

#if os(iOS)

    import CoreGraphics
    import SwiftUI

    public enum SignatureEmblemGuides {
        /// The night the bloom sits in — a barely-lit pocket of warm air
        /// instead of dead flat black, so the emblem has depth before a
        /// single petal is drawn.
        public static func drawAtmosphere(
            in context: inout GraphicsContext,
            center: CGPoint,
            radius: CGFloat
        ) {
            let atmosphereRadius = radius * SignatureEmblemTuning.atmosphereFraction
            let rect = CGRect(
                x: center.x - atmosphereRadius,
                y: center.y - atmosphereRadius,
                width: atmosphereRadius * 2,
                height: atmosphereRadius * 2
            )
            context.fill(
                Path(ellipseIn: rect),
                with: .radialGradient(
                    SignatureEmblemTuning.atmosphereGradient(),
                    center: center,
                    startRadius: 0,
                    endRadius: atmosphereRadius
                )
            )
        }

        /// Stable warmth gives the emblem presence before any petal light.
        public static func drawAmbientEmber(
            in context: inout GraphicsContext,
            center: CGPoint,
            radius: CGFloat
        ) {
            let emberRadius = radius * 1.04
            let emberRect = CGRect(
                x: center.x - emberRadius,
                y: center.y - emberRadius,
                width: emberRadius * 2,
                height: emberRadius * 2
            )
            context.fill(
                Path(ellipseIn: emberRect),
                with: .radialGradient(
                    Gradient(colors: [
                        Tint.primary.opacity(SignatureEmblemTuning.ambientOpacity),
                        .clear,
                    ]),
                    center: center,
                    startRadius: 0,
                    endRadius: emberRadius
                )
            )
        }

        public static func drawRing(
            in context: inout GraphicsContext,
            center: CGPoint,
            radius: CGFloat
        ) {
            let ringRadius = radius * SignatureEmblemTuning.ringFraction
            let rect = CGRect(
                x: center.x - ringRadius,
                y: center.y - ringRadius,
                width: ringRadius * 2,
                height: ringRadius * 2
            )
            context.stroke(
                Path(ellipseIn: rect),
                with: .color(Surface.cardTint),
                lineWidth: 1
            )
        }

        /// Equal dashed leaves provide the stable one-sixth reference that
        /// makes live petals inside or outside the guide meaningful at a glance.
        public static func drawEqualShareGhost(
            in context: inout GraphicsContext,
            center: CGPoint,
            radius: CGFloat,
            count: Int
        ) {
            guard count > 0 else { return }
            let share = SignatureEmblemTuning.equalShare
            let length = radius * SignatureEmblemTuning.reachFraction(volumeShare: share)
            let halfWidth = SignatureEmblemTuning.halfWidth(
                volumeShare: share,
                length: length,
                radius: radius
            )
            let leaf = SignatureEmblemTuning.petalPath(
                length: length,
                halfWidth: halfWidth
            )

            for index in 0 ..< count {
                let angle = (Double(index) / Double(count)) * 2 * .pi - .pi / 2
                var transform = CGAffineTransform(
                    translationX: center.x,
                    y: center.y
                )
                transform = transform.rotated(by: angle)
                context.stroke(
                    leaf.applying(transform),
                    with: .color(
                        Ink.primary.opacity(SignatureEmblemTuning.ghostOpacity)
                    ),
                    style: StrokeStyle(
                        lineWidth: SignatureEmblemTuning.ghostLineWidth,
                        dash: SignatureEmblemTuning.ghostDash
                    )
                )
            }
        }
    }

#endif
