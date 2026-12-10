//
//  GlassStyle.swift
//  vivobody
//
//  iOS 26 Liquid Glass surface vocabulary. Wraps `.glassEffect()`
//  with project-specific shapes and tints, and nothing else — the
//  system material owns the rim lighting, specular highlights, and
//  accessibility fallbacks (Reduce Transparency / Increase Contrast).
//  No hand-drawn strokes or sheens are layered on top: they double
//  the system's own highlights and don't adapt when the material
//  changes appearance.
//
//  Why a centralised modifier rather than per-site glass calls:
//    • One file to tweak when iOS reshapes the `.glassEffect` API.
//    • Lets the rest of the codebase stop reasoning about materials
//      and just say `.glassCard()` / `.glassChip()`.
//

import SwiftUI
import VivoKit

extension View {
    /// Plain content surface — the translucent neutral fill of a card
    /// or row with NO `.glassEffect`. Liquid Glass belongs to the
    /// floating controls/navigation layer; the scrolling content
    /// beneath it (stat cards, list rows, tables) is a resting
    /// surface, so the glass that genuinely floats (search pill, CTA,
    /// MiniBar, chips) keeps its meaning and lists stay cheap to
    /// render. Same shape/tint vocabulary as `glassCard`, so swapping
    /// one for the other is a drop-in.
    func contentCard(
        cornerRadius: CGFloat = Radius.card,
        tint: Color? = nil,
        bright: Bool = false
    ) -> some View {
        modifier(ContentSurfaceModifier(cornerRadius: cornerRadius, tint: tint, bright: bright))
    }

    /// Chip-radius content surface — see `contentCard`.
    func contentChip(
        cornerRadius: CGFloat = Radius.chip,
        tint: Color? = nil,
        bright: Bool = false
    ) -> some View {
        modifier(ContentSurfaceModifier(cornerRadius: cornerRadius, tint: tint, bright: bright))
    }

    /// Standard card-shaped Liquid Glass surface. Reserve for the
    /// controls/navigation layer that floats above content; resting
    /// content cards and rows should use `contentCard` instead. The
    /// system material supplies the edge lighting and specular
    /// response; only the translucent fill tint is ours.
    func glassCard(
        cornerRadius: CGFloat = Radius.card,
        tint: Color? = nil,
        bright: Bool = false,
        interactive: Bool = false
    ) -> some View {
        modifier(GlassCardModifier(cornerRadius: cornerRadius, tint: tint, bright: bright, interactive: interactive))
    }

    /// Chip / small surface — same idea, tighter radius.
    func glassChip(
        cornerRadius: CGFloat = Radius.chip,
        tint: Color? = nil,
        bright: Bool = false,
        interactive: Bool = false
    ) -> some View {
        modifier(GlassCardModifier(cornerRadius: cornerRadius, tint: tint, bright: bright, interactive: interactive))
    }

    /// Pill / capsule glass — used for floating buttons and chips
    /// where the shape is fully rounded.
    func glassPill(tint: Color? = nil, bright: Bool = false, interactive: Bool = false) -> some View {
        modifier(GlassCardModifier(cornerRadius: Radius.pill, tint: tint, bright: bright, interactive: interactive))
    }

    /// Button/control glass carrying a caller-owned accent. The color
    /// rides as the glass material's own tint — never as an opaque
    /// fill underneath, which would leave the lensing nothing to
    /// refract and flatten the control into a painted slab.
    func coloredGlassControl(
        cornerRadius: CGFloat = Radius.chip,
        fill: Color? = nil,
        interactive: Bool = true
    ) -> some View {
        modifier(ColoredGlassControlModifier(cornerRadius: cornerRadius, fill: fill, interactive: interactive))
    }

    /// Neutral elevation. Lifts a CTA or card off the pure-black
    /// backdrop with a soft black shadow — no colored bloom. The
    /// warm orange / green halos stay reserved for the genuine
    /// moments that own their own glow (PR celebration, active-card
    /// focus, set completion), so those finally read as special
    /// rather than every button faking importance.
    func softElevation(radius: CGFloat = 12, y: CGFloat = 6, opacity: Double = 0.35) -> some View {
        self.shadow(color: .black.opacity(opacity), radius: radius, y: y)
    }

    /// The single point through which `.glassEffect` reaches the
    /// codebase. Every other modifier in this file (`glassCard`,
    /// `glassChip`, `glassPill`, `coloredGlassControl`) and every
    /// external caller routes here, so when iOS reshapes the
    /// `.glassEffect` API there is exactly one site to update.
    func glassTinted(
        _ tint: Color? = nil,
        interactive: Bool = false,
        in shape: some Shape
    ) -> some View {
        let glass: Glass = interactive ? .regular.interactive() : .regular
        return glassEffect(tint.map { glass.tint($0) } ?? glass, in: shape)
    }
}

private struct ColoredGlassControlModifier: ViewModifier {
    let cornerRadius: CGFloat
    let fill: Color?
    var interactive: Bool = true

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        return content
            .background {
                // Neutral (untinted) controls keep the faint surface
                // wash so tracks and idle chips read as a resting
                // surface; translucent, so the lensing stays live.
                if fill == nil {
                    shape.fill(Surface.cardTint)
                }
            }
            .glassTinted(fill, interactive: interactive, in: shape)
            .containerShape(shape)
            .contentShape(shape)
    }
}

private struct GlassCardModifier: ViewModifier {
    let cornerRadius: CGFloat
    let tint: Color?
    var bright: Bool = false
    var interactive: Bool = false

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        return content
            .background {
                ZStack {
                    if let tint {
                        shape.fill(tint.opacity(0.14))
                    } else {
                        shape.fill(bright ? Surface.cardTintBright : Surface.cardTint)
                    }
                }
            }
            .glassTinted(interactive: interactive, in: shape)
            .containerShape(shape)
            .contentShape(shape)
    }
}

/// Resting content surface: the same translucent fill as
/// `GlassCardModifier` but without `.glassEffect`, so content cards
/// and rows don't compete with the floating glass controls above them.
private struct ContentSurfaceModifier: ViewModifier {
    let cornerRadius: CGFloat
    let tint: Color?
    var bright: Bool = false

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        return content
            .background {
                if let tint {
                    shape.fill(tint.opacity(reduceTransparency ? 0.40 : 0.14))
                } else {
                    shape.fill(bright ? Surface.cardTintBright : Surface.cardTint)
                }
            }
    }
}
