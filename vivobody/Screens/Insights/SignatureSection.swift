//
//  SignatureSection.swift
//  vivobody
//
//  The lifetime distribution stays separate from the dated training map.
//

import SwiftUI
import VivoKit

struct SignatureSection: View {
    let signature: TrainingSignature
    let volume: [MuscleVolumeStat]
    @State private var selection: MuscleGroup?

    private var selected: SignaturePetal? {
        signature.petals.first { $0.group == (selection ?? signature.dominantGroup) }
            ?? signature.petals.max { $0.volumeShare < $1.volumeShare }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.lg) {
            if !signature.hasVolume {
                Text("waiting for your first logged set")
                    .panelLegend()
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, Space.sm)
            } else if let selected {
                RegionPortrait(petal: selected, volume: volume)
                SectionHeader(title: "Training split", trailing: focusLabel)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text(SignatureAccessibilityDescription.text(for: signature)))
                    .accessibilityIdentifier("insightsSignatureSection")

                SignatureAccessibilitySpectrum(signature: signature, selected: selected.group) { group in
                    guard group != selected.group else { return }
                    Haptics.selection(playsSound: false)
                    selection = group
                }

                Text("Share of all effective sets. The dashed line marks an equal split, not a target. Evenness describes how equally the regions share the work.")
                    .font(Typography.caption)
                    .foregroundStyle(Ink.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                StatStrip(
                    stats: [
                        Stat(
                            value: signature.hasVolume
                                ? "\(Int((signature.balance * 100).rounded()))"
                                : "—",
                            unit: signature.hasVolume ? "%" : nil,
                            label: "Evenness"
                        ),
                        Stat(
                            value: "\(signature.trainedGroupCount)/6",
                            label: "Regions trained"
                        ),
                    ],
                    valueFont: Typography.statValue
                )
                .padding(.vertical, Space.xs)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var focusLabel: String {
        guard signature.hasSignature else { return "Awaiting history" }
        if let group = signature.dominantGroup {
            return "\(group.displayName)-led"
        }
        if signature.trainedGroupCount == MuscleGroup.allCases.count,
           signature.balance >= TrainingSignature.evenBalanceThreshold
        {
            return "Evenly spread"
        }
        return "No single lead"
    }
}

private struct RegionPortrait: View {
    let petal: SignaturePetal
    let volume: [MuscleVolumeStat]
    @State private var visible = false
    @State private var mounted = false
    @Environment(\.dynamicTypeSize) private var typeSize

    private var pose: ThermalFocus.Pose {
        switch petal.group {
        case .arms: .init(angle: -0.55, y: 1.29, field: 6.4, x: 0.18)
        case .shoulders: .init(angle: -0.75, y: 1.44, field: 7.8, x: 0.08)
        case .back: .init(angle: 2.93, y: 1.35, field: 10.5, x: -0.12)
        case .chest: .init(angle: -0.32, y: 1.42, field: 8.4, x: -0.09)
        case .legs: .init(angle: -0.37, y: 0.70, field: 10.6, x: -0.10)
        case .core: .init(angle: -0.45, y: 1.15, field: 8, x: -0.10)
        }
    }

    private var channels: [String: MuscleMapChannels] {
        var result: [String: MuscleMapChannels] = [:]
        let trained = volume.filter { $0.muscle.group == petal.group && $0.allTimeEffectiveSets > 0 }
        let peak = trained.map(\.allTimeEffectiveSets).max() ?? 1
        for stat in trained {
            for name in stat.muscle.nodeNames {
                result[name] = MuscleMapChannels(intensity: stat.allTimeEffectiveSets / peak)
            }
        }
        return result
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .bottomLeading) {
                RadialGradient(colors: [.white.opacity(0.32), .clear], center: .init(x: 0.72, y: 0.45), startRadius: 0, endRadius: 190)
                    .mask(LinearGradient(colors: [.clear, .white, .white, .clear], startPoint: .top, endPoint: .bottom))
                if mounted {
                    RotatableBodyModel(renderHeight: 250, channels: channels,
                                       thermal: ThermalFocus(pose: pose, exerciseID: nil, history: true, pick: nil, timeline: true))
                        .mask(LinearGradient(colors: [.clear, .white, .white, .white, .clear], startPoint: .top, endPoint: .bottom))
                        .mask(LinearGradient(colors: [.clear, .black, .black, .black, .clear], startPoint: .leading, endPoint: .trailing))
                        .allowsHitTesting(false)
                }
                if !typeSize.isAccessibilitySize {
                    readout.padding(.bottom, Space.md)
                }
            }
            .frame(height: 250)
            .clipped()
            .onScrollVisibilityChange(threshold: 0.01) { visible = $0 }
            .task(id: visible) {
                // Don't decode a second body archive for a fast pass through Anatomy.
                if visible {
                    try? await Task.sleep(for: .milliseconds(95))
                }
                guard !Task.isCancelled else { return }
                mounted = visible
            }
            if typeSize.isAccessibilitySize {
                readout
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(petal.group.displayName), \(signatureShareSpokenLabel(petal.volumeShare)) of all effective sets")
        .accessibilityIdentifier("insightsRegionPortrait")
    }

    private var readout: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(petal.group.displayName).font(.system(.title2, design: .rounded, weight: .semibold))
            Text(signatureShareLabel(petal.volumeShare)).font(.system(size: 62, weight: .semibold, design: .rounded))
            Text("Effective sets").instrumentCaption()
        }
        .shadow(color: .black, radius: 5)
    }
}
