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
                            TrainingImpression(print: overview.trainingPrint, workouts: overview.totalWorkouts, totalSets: overview.totalSets)
                                .frame(width: w * 1.02, height: w * 1.02)
                                .blendMode(.screen)
                                .position(x: w * 0.655, y: h * 0.57)
                                .mask(LinearGradient(colors: [.black, .black, .clear], startPoint: .top, endPoint: .bottom))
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
}
