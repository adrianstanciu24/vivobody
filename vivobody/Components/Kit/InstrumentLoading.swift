//  InstrumentLoading.swift
//  Delay the status, not the layout: short reads should never flash a progress cue.

import SwiftUI
import VivoKit

struct InstrumentLoading: View {
    let label: String
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var visible = false

    var body: some View {
        let animate = !reduceMotion && !RotatableBodyModel.isStaticBodyForced && !ProcessInfo.processInfo.isLowPowerModeEnabled
        HStack(spacing: Space.sm) {
            Text(label)
                .instrumentCaption()
                .fixedSize(horizontal: false, vertical: true)
                .layoutPriority(1)
            Capsule()
                .fill(LinearGradient(colors: [Tint.primary, Tint.primary.opacity(0.12)],
                                     startPoint: .leading, endPoint: .trailing))
                .frame(minWidth: Space.lg)
                .frame(height: 2)
                .phaseAnimator(visible && animate ? [false, true] : [true]) { content, bright in
                    content.opacity(bright ? 1 : 0.35)
                } animation: { _ in .easeInOut(duration: 1.4) }
        }
        .opacity(visible ? 1 : 0)
        .animation(animate ? .easeOut(duration: 0.18) : nil, value: visible)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityHidden(!visible)
        .allowsHitTesting(false)
        .task {
            try? await Task.sleep(for: .milliseconds(200))
            guard !Task.isCancelled else { return }
            visible = true
        }
    }
}

struct PendingTrainingRows: View {
    var body: some View {
        VStack(spacing: Space.sm) {
            ForEach(0 ..< 3, id: \.self) { index in
                if index > 0 {
                    Divider()
                }
                HStack(spacing: Space.lg) {
                    VStack(alignment: .leading, spacing: Space.xs) {
                        Text("Exercise name").font(Typography.headline)
                        Text("Training date").font(Typography.caption)
                    }
                    Spacer()
                    Text("Value").font(Typography.metricInline)
                }
                .foregroundStyle(Ink.secondary)
                .redacted(reason: .placeholder)
                .frame(minHeight: 68)
            }
        }
        .accessibilityHidden(true)
    }
}
