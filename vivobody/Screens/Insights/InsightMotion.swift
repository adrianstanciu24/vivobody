//
//  InsightMotion.swift
//  vivobody
//
//  One quiet first reading per instrument, with detents tied to
//  discrete selections rather than the speed of incoming touches.
//

import SwiftUI

extension View {
    func insightTrace() -> some View {
        modifier(InsightTrace())
    }

    func insightDetents(_ selection: some Equatable) -> some View {
        modifier(InsightDetents(selection: selection))
    }
}

private struct InsightDetents<Selection: Equatable>: ViewModifier {
    let selection: Selection
    @State private var last: ContinuousClock.Instant?

    func body(content: Content) -> some View {
        content.onChange(of: selection) {
            let now = ContinuousClock.now
            if let last, now - last < .milliseconds(65) {
                return
            }
            last = now
            Haptics.selection(playsSound: false)
        }
    }
}

private struct InsightTrace: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var drawn = false

    func body(content: Content) -> some View {
        let still = reduceMotion || ProcessInfo.processInfo.isLowPowerModeEnabled
        content
            .mask {
                // Keep the whole scale legible while the bright edge travels.
                GeometryReader { proxy in
                    LinearGradient(stops: [
                        .init(color: .white, location: 0.46),
                        .init(color: .white.opacity(0.22), location: 0.54)
                    ], startPoint: .leading, endPoint: .trailing)
                        .frame(width: proxy.size.width * 2.4)
                        .offset(x: -proxy.size.width * (drawn || still ? 0 : 1.4))
                }
            }
            .onScrollVisibilityChange(threshold: 0.16) { visible in
                guard visible, !drawn else { return }
                withAnimation(still ? nil : .easeOut(duration: 0.46)) { drawn = true }
            }
    }
}
