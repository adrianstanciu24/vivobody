//  TrainingTotals.swift
//  History knows time and volume before records arrive; Me needs the whole strip at once.

import SwiftUI
import VivoKit

struct TrainingTotals: View {
    let workouts: Int
    let seconds: TimeInterval
    let count: Int?
    let label: String
    let besideDetail: Bool
    var loading = false

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let minutes = Int(seconds / 60)
        let time = minutes == 0 && seconds > 0 ? "<1m" : minutes < 60 ? "\(minutes)m" : "\(minutes / 60)h \(minutes % 60)m"
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12)) : AnyLayout(HStackLayout(spacing: 0))
        layout {
            stat(loading ? nil : "\(workouts)", workouts == 1 ? "Workout" : "Workouts")
            separation
            stat(loading ? nil : time, "Training time")
                .accessibilityLabel("Training time, \(Duration.seconds(seconds).formatted(.units(allowed: [.hours, .minutes, .seconds], width: .wide)))")
            separation
            stat(count.map(String.init), label)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, besideDetail ? Space.sm : Space.lg)
        .overlay(alignment: .bottom) { Divider() }
    }

    @ViewBuilder
    private var separation: some View {
        if !typeSize.isAccessibilitySize {
            Spacer(minLength: 4)
            Divider().frame(height: 44)
            Spacer(minLength: 4)
        }
    }

    private func stat(_ value: String?, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value ?? "—")
                .foregroundStyle(value == nil ? Ink.quaternary : Ink.primary)
                .font(.system(.largeTitle, weight: .semibold))
                .tracking(-1.4)
                .monospacedDigit()
            Text(label.uppercased())
                .font(.caption.monospaced())
                .tracking(1)
                .foregroundStyle(Ink.secondary)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(value.map { "\($0) \(label)" } ?? "Loading \(label)")
        .accessibilityHidden(loading)
    }
}
