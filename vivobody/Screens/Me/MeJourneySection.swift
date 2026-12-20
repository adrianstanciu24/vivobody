//  MeJourneySection.swift
//  Keep the training print and its totals aligned while the archive is read.

import SwiftUI
import VivoKit

struct MeJourneySection: View {
    let overview: ArchiveOverview
    let loading: Bool
    let besideDetail: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Color.clear
                .aspectRatio(1.04, contentMode: .fit)
                .overlay {
                    GeometryReader { proxy in
                        let w = proxy.size.width
                        let h = proxy.size.height
                        ZStack(alignment: .topLeading) {
                            impression
                                .frame(width: w * 1.02, height: w * 1.02)
                                .rotationEffect(.degrees(angle))
                                .saturation(1.12)
                                .blendMode(.screen)
                                .position(x: w * 0.655, y: h * 0.57)
                                .mask(LinearGradient(colors: [.black, .black, .clear], startPoint: .top, endPoint: .bottom))
                                .accessibilityHidden(true)
                            Text("ME")
                                .font(.system(size: w * 0.43, weight: .bold, design: .rounded))
                                .tracking(-w * 0.035)
                                .foregroundStyle(Ink.studio)
                                .offset(x: -w * 0.022, y: -w * 0.07)
                                .accessibilityLabel("Me")
                                .accessibilityAddTraits(.isHeader)
                                .accessibilityIdentifier("meTrainingPrint")
                        }
                    }
                }
                .overlay(alignment: .bottomLeading) {
                    if loading {
                        InstrumentLoading(label: "Analyzing workouts")
                    } else if let date = overview.trainingSince {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("TRAINING SINCE")
                            Text(date.formatted(.dateTime.month(.abbreviated).year()).uppercased())
                                .fontWeight(.bold)
                        }
                        .font(.caption.monospaced())
                        .tracking(1)
                        .foregroundStyle(Ink.studio)
                        .shadow(color: .black, radius: 3)
                        .accessibilityElement(children: .combine)
                    }
                }
            if loading || overview.totalWorkouts > 0 {
                TrainingTotals(workouts: overview.totalWorkouts, seconds: overview.trainingSeconds,
                               count: loading ? nil : overview.totalSets, label: overview.totalSets == 1 ? "Set" : "Sets",
                               besideDetail: besideDetail, loading: loading)
            } else {
                Text("Your training starts here.")
                    .font(Typography.title)
                    .padding(.vertical, Space.lg)
                Divider()
            }
        }
    }

    private var angle: Double {
        overview.trainingSince == nil ? 19 : 14 + Double(overview.trainingPrint.seed % 1200) / 100
    }

    @ViewBuilder
    private var impression: some View {
        if loading || overview.trainingSince == nil {
            Image(.trainingPrint).resizable().scaledToFit()
        } else {
            GeometryReader { proxy in
                Rectangle().fill(.white)
                    .colorEffect(printShader(size: proxy.size))
            }
        }
    }

    private func printShader(size: CGSize) -> Shader {
        let print = overview.trainingPrint
        func part(_ shift: Int) -> Float {
            Float((print.seed >> shift) & 0xFFFF) / 65535
        }
        func share(_ group: MuscleGroup) -> Float {
            Float(print.sets[group, default: 0]) / Float(max(1, overview.totalSets))
        }
        let workouts = Float(overview.totalWorkouts)
        let intervals = Float(print.closeIntervals)
        let records = Float(print.records)
        return ShaderLibrary.trainingImpression(
            .float2(size),
            .float4(part(0), part(16), part(32), part(48)),
            .float4(workouts / (workouts + 80), intervals / (intervals + 18),
                    records / (records + 12), Float(print.grain >> 48) / 65535),
            .float3(share(.chest), share(.back), share(.shoulders)),
            .float3(share(.legs), share(.arms), share(.core))
        )
    }
}
