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
        if traits.accessibilityContrast == .high {
            return traits.userInterfaceStyle == .dark ? .white : .black
        }
        return traits.userInterfaceStyle == .dark ? UIColor(studio) : .black
    })
}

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
