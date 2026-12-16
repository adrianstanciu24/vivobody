//
//  ExerciseDetailBottomBar.swift
//  vivobody
//
//  Exercise Detail's safe-area action. The leaf renders immutable pick
//  state while the root screen owns presentation, navigation, haptics,
//  and the resulting action.
//

import SwiftUI
import VivoKit

struct ExerciseDetailBottomBar: View {
    let onAddToWorkout: (() -> Void)?

    var body: some View {
        if let onAddToWorkout {
            addToWorkoutControl(action: onAddToWorkout)
        }
    }

    private func addToWorkoutControl(
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 0) {
                Text("Add to workout")
                    .font(Typography.title)
                    .tracking(0.4)
                Spacer(minLength: 8)
                Image(systemName: "arrow.right")
                    .font(Typography.sectionHeading)
                    .accessibilityHidden(true)
            }
            .foregroundStyle(Tint.onAccent)
            .padding(.horizontal, Space.xxl)
            .padding(.vertical, Space.xl)
            .frame(maxWidth: .infinity)
            .coloredGlassControl(
                cornerRadius: Radius.card,
                fill: Tint.inProgress,
                interactive: true
            )
        }
        .buttonStyle(.plain)
        .padding(.horizontal, Space.gutter)
        .padding(.bottom, 8)
        .padding(.top, 12)
    }
}
