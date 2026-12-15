//
//  MuscleFocusOverlay.swift
//  vivobody
//
//  The close-up's camera mark, identity and return path stay on the
//  original viewport so inspecting a muscle never replaces the scene.
//

import SwiftUI
import VivoKit

struct MuscleFocusOverlay: View {
    let pick: ThermalFocus.Pick
    let band: MuscleDevelopmentBand
    let offset: CGFloat
    let bleed: CGFloat
    let close: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var landed = false

    var body: some View {
        ZStack(alignment: .top) {
            GeometryReader { proxy in
                let start = bleed / max(1, proxy.size.height)
                LinearGradient(stops: [
                    .init(color: .black.opacity(0.72), location: 0),
                    .init(color: .clear, location: 0.24),
                    .init(color: .clear, location: 0.55),
                    .init(color: .black, location: 0.96)
                ], startPoint: UnitPoint(x: 0.5, y: start), endPoint: .bottom)
            }
            .padding(.top, -bleed)
            .allowsHitTesting(false)

            if pick.point != nil {
                leader
                    .padding(.top, offset)
                    .opacity(landed ? 1 : 0)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }

            VStack(alignment: .leading) {
                HStack {
                    Button(action: close) {
                        Label("Training map", systemImage: "chevron.left")
                            .font(.system(.subheadline, design: .rounded, weight: .semibold))
                            .frame(minHeight: Space.tapMin)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Close muscle focus")
                    .accessibilityIdentifier("insightsCloseMuscle")
                    Spacer()
                    Text(pick.muscle.group.displayName)
                        .instrumentCaption()
                        .accessibilityHidden(true)
                }
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                Spacer()
                if !typeSize.isAccessibilitySize {
                    MuscleFocusCaption(muscle: pick.muscle, band: band)
                        .padding(.bottom, Space.md)
                        .allowsHitTesting(false)
                }
            }
            .padding(.horizontal, Space.gutter)
        }
        .foregroundStyle(Ink.studio)
        .task(id: pick) {
            guard !reduceMotion, !RotatableBodyModel.isStaticBodyForced, !ProcessInfo.processInfo.isLowPowerModeEnabled else {
                landed = true
                return
            }
            landed = false
            try? await Task.sleep(for: .milliseconds(420))
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.14)) { landed = true }
        }
    }

    private var leader: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let target = CGPoint(x: size.width / 2, y: size.height * ThermalFocus.Pick.inspectionY)
            Path { path in
                path.move(to: target)
                path.addLine(to: CGPoint(x: Space.gutter + 6, y: size.height * 0.62))
                path.addLine(to: CGPoint(x: Space.gutter + 6, y: size.height * 0.70))
            }
            .stroke(Ink.studio.opacity(0.75), lineWidth: 0.8)
            Circle().fill(Ink.studio).frame(width: 6, height: 6).position(target)
        }
        .shadow(color: .black, radius: 2)
    }
}

struct MuscleFocusCaption: View {
    let muscle: Muscle
    let band: MuscleDevelopmentBand

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            Text(muscle.displayName)
                .font(.system(.largeTitle, design: .rounded, weight: .semibold))
                .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                .minimumScaleFactor(0.70)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("insightsMuscleName")
            Text("Development: \(band.displayName)")
                .instrumentCaption()
                .accessibilityIdentifier("insightsMuscleDevelopment")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
