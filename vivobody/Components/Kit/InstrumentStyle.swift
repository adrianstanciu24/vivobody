//
//  InstrumentStyle.swift
//  vivobody
//
//  Shared instrument finishes stay local to training, separate from general navigation chrome.
//

import SwiftUI
import VivoKit

extension Surface {
    static let instrument = Color(UIColor { traits in
        let dark = traits.userInterfaceStyle == .dark
        if traits.accessibilityContrast == .high {
            return dark ? .black : .white
        }
        return dark
            ? UIColor(red: 9 / 255, green: 9 / 255, blue: 8 / 255, alpha: 1)
            : UIColor(red: 243 / 255, green: 242 / 255, blue: 237 / 255, alpha: 1)
    })
}

extension View {
    func instrumentCaption() -> some View {
        font(.system(.caption, design: .monospaced, weight: .medium))
            .tracking(1)
            .textCase(.uppercase)
            .foregroundStyle(Ink.secondary)
    }
}

struct InstrumentLamp: View {
    var size: CGFloat = 7

    var body: some View {
        Circle()
            .fill(Tint.primary)
            .frame(width: size, height: size)
            .shadow(color: Tint.primary.opacity(0.85), radius: 5)
            .accessibilityHidden(true)
    }
}

struct InstrumentActionFace: View {
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        let outline = RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
        ZStack {
            if contrast == .increased {
                Tint.primary
            } else {
                LinearGradient(colors: [
                    Color(red: 1, green: 0.54, blue: 0.21),
                    Color(red: 1, green: 0.44, blue: 0.12),
                    Color(red: 1, green: 0.34, blue: 0.04)
                ], startPoint: .topLeading, endPoint: .bottomTrailing)
                Canvas { context, size in
                    var lines = Path()
                    for i in 0 ..< 32 {
                        let x = size.width - 70 - CGFloat(i) * 3.5
                        lines.move(to: CGPoint(x: x, y: size.height))
                        lines.addLine(to: CGPoint(x: x + 32, y: 0))
                    }
                    context.stroke(lines, with: .linearGradient(
                        Gradient(colors: [.clear, .black.opacity(0.12), .clear]),
                        startPoint: CGPoint(x: size.width - 165, y: 0),
                        endPoint: CGPoint(x: size.width - 40, y: 0)
                    ), lineWidth: 0.65)
                }
                outline.strokeBorder(.white.opacity(0.3), lineWidth: 1)
            }
        }
        .clipShape(outline)
        .shadow(color: Tint.primary.opacity(0.10), radius: 14, y: 5)
        .accessibilityHidden(true)
    }
}
