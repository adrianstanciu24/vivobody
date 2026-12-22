//
//  InstrumentStyle.swift
//  vivobody
//
//  Shared instrument finishes stay local to training, separate from general navigation chrome.
//

import SwiftUI
import VivoKit

extension Ink {
    static let studio = Color(red: 0.96, green: 0.955, blue: 0.935)
    static let training = Color(UIColor { traits in
        traits.accessibilityContrast == .high ? .white : UIColor(studio)
    })
}

extension Surface {
    static let instrument = Color(UIColor { traits in
        traits.accessibilityContrast == .high
            ? .black
            : UIColor(red: 9 / 255, green: 9 / 255, blue: 8 / 255, alpha: 1)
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

struct EmptyTrainingMessage: View {
    let title: String
    let detail: String

    var body: some View {
        VStack(alignment: .leading, spacing: Space.md) {
            HStack(spacing: Space.sm) {
                Rectangle().fill(Tint.primary).frame(width: 9, height: 9)
                Rectangle().fill(Ink.secondary.opacity(0.3)).frame(height: 1)
            }
            .accessibilityHidden(true)
            Text(title.uppercased())
                .font(.system(.largeTitle, design: .rounded, weight: .bold))
                .tracking(-1.3)
                .foregroundStyle(Ink.studio)
                .accessibilityLabel(title)
            Text(detail)
                .font(.body)
                .foregroundStyle(Ink.secondary)
        }
        .fixedSize(horizontal: false, vertical: true)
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
