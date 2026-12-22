//  TrainingImpression.swift
//  Draws a training print, or its faint outline before the first workout.

import SwiftUI

struct TrainingImpression: View {
    var print = TrainingPrint()
    var workouts = 0
    var totalSets = 0

    var body: some View {
        GeometryReader { proxy in
            Rectangle().fill(.white)
                .colorEffect(shader(size: proxy.size))
        }
        .aspectRatio(1, contentMode: .fit)
        .rotationEffect(.degrees(print.angle))
        .saturation(1.12)
        .accessibilityHidden(true)
    }

    private func shader(size: CGSize) -> Shader {
        let ink = print.ink(workouts: workouts, totalSets: totalSets)
        return ShaderLibrary.trainingImpression(
            .float2(size),
            .float4(ink.seed.x, ink.seed.y, ink.seed.z, ink.seed.w),
            .float4(ink.history.x, ink.history.y, ink.history.z, ink.history.w),
            .float4(ink.upper.x, ink.upper.y, ink.upper.z, ink.upper.w),
            .float3(ink.lower.x, ink.lower.y, ink.lower.z)
        )
    }
}
