//
//  WidgetChrome.swift
//  vivobody
//
//  Shared type for the configurable widgets.
//

import SwiftUI
import VivoKit
import WidgetKit

extension View {
    func widgetBackground() -> some View {
        environment(\.colorScheme, .dark)
            .containerBackground(for: .widget) { Surface.background }
    }

    func poster(_ size: CGFloat) -> some View {
        font(.system(size: size, weight: .heavy)).tracking(-size * 0.045)
            .textCase(.uppercase).lineLimit(1).minimumScaleFactor(0.55)
    }

    func notation() -> some View {
        font(.system(size: 10, weight: .semibold, design: .monospaced))
            .tracking(0.6)
            .textCase(.uppercase)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
    }
}

struct WidgetCardHeader: View {
    let title: String
    let timeframe: String

    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: Space.xs) {
                Text(title)
                Spacer(minLength: 0)
                Text(timeframe)
            }
            .notation()
            Rectangle().frame(height: 1)
        }
        .accessibilityElement(children: .combine)
    }
}

enum WidgetFormat {
    static var weightUnit: WidgetWeightUnit {
        let raw = UserDefaults(suiteName: WidgetShared.appGroup)?
            .string(forKey: WidgetShared.weightUnitKey) ?? WidgetWeightUnit.lb.rawValue
        return WidgetWeightUnit(rawValue: raw) ?? .lb
    }
}
