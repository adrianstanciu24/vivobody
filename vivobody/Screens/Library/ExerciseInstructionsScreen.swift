//
//  ExerciseInstructionsScreen.swift
//  vivobody
//
//  Presents an exercise's authored execution instructions as labeled,
//  glanceable sections reached from the exercise detail screen.
//

import SwiftUI
import VivoKit

struct ExerciseInstructionsScreen: View {
    let exerciseName: String
    let execution: ExecutionInstructions?

    init(item: ExerciseCatalogItem) {
        exerciseName = item.name
        execution = item.execution
    }

    init(exerciseName: String, execution: ExecutionInstructions) {
        self.exerciseName = exerciseName
        self.execution = execution
    }

    var body: some View {
        ScrollView(.vertical) {
            LazyVStack(alignment: .leading, spacing: Space.section) {
                Text(exerciseName)
                    .font(Typography.display)
                    .foregroundStyle(Ink.primary)
                    .fixedSize(horizontal: false, vertical: true)

                if let execution {
                    instructionSection(
                        title: "Starting position",
                        body: execution.startingPosition,
                        identifier: "exercise-execution-starting-position"
                    )
                    instructionSection(
                        title: "Movement",
                        body: execution.movement,
                        identifier: "exercise-execution-movement"
                    )
                    instructionSection(
                        title: "Endpoint",
                        body: execution.endpoint,
                        identifier: "exercise-execution-endpoint"
                    )
                    if let returnPhase = execution.returnPhase {
                        instructionSection(
                            title: "Return",
                            body: returnPhase,
                            identifier: "exercise-execution-return"
                        )
                    }
                    instructionSection(
                        title: "Keep controlled",
                        body: execution.controlledJoints,
                        identifier: "exercise-execution-controlled-joints"
                    )
                    instructionSection(
                        title: "Support and posture",
                        body: execution.supportAndPosture,
                        identifier: "exercise-execution-support-posture"
                    )
                    compensationsSection(execution.disqualifyingCompensations)
                    if let sideOrDirection = execution.sideOrDirection {
                        instructionSection(
                            title: "Sides and direction",
                            body: sideOrDirection,
                            identifier: "exercise-execution-side-direction"
                        )
                    }
                }
            }
            .padding(.top, Space.sm)
            .padding(.bottom, Space.section)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .contentMargins(.horizontal, Space.gutter, for: .scrollContent)
        .scrollBounceBehavior(.basedOnSize, axes: .vertical)
        .screenBackground()
        .navigationTitle("How to perform")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func instructionSection(
        title: String,
        body: String,
        identifier: String
    ) -> some View {
        VStack(alignment: .leading, spacing: Space.sm) {
            Text(title)
                .font(Typography.title)
                .foregroundStyle(Tint.primaryText)
                .accessibilityAddTraits(.isHeader)

            Text(body)
                .font(Typography.body)
                .foregroundStyle(Ink.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(Space.xl)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentCard()
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(identifier)
    }

    private func compensationsSection(_ compensations: [String]) -> some View {
        VStack(alignment: .leading, spacing: Space.sm) {
            HStack(spacing: Space.xs) {
                PulsingWarningIcon()

                Text("Compensations")
            }
            .font(Typography.title)
            .foregroundStyle(Tint.primaryText)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Warning: Compensations")
            .accessibilityAddTraits(.isHeader)

            ForEach(compensations, id: \.self) { compensation in
                Text(compensation)
                    .font(Typography.body)
                    .foregroundStyle(Ink.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(Space.xl)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentCard()
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("exercise-execution-compensations")
    }
}

private struct PulsingWarningIcon: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Image(systemName: "exclamationmark.triangle.fill")
            .symbolEffect(.breathe, isActive: !reduceMotion)
            .accessibilityHidden(true)
    }
}

/// Compact labeled copy used when bundled exercise identity is shown inside
/// the editor rather than on the dedicated instruction screen.
struct ExerciseInstructionSummary: View {
    let execution: ExecutionInstructions

    var body: some View {
        summaryEntry(title: "Starting position", text: execution.startingPosition)
        summaryEntry(title: "Movement", text: execution.movement)
        summaryEntry(title: "Endpoint", text: execution.endpoint)
        if let returnPhase = execution.returnPhase {
            summaryEntry(title: "Return", text: returnPhase)
        }
        summaryEntry(title: "Keep controlled", text: execution.controlledJoints)
        summaryEntry(title: "Support and posture", text: execution.supportAndPosture)
        VStack(alignment: .leading, spacing: Space.xs) {
            Text("Compensations")
                .font(Typography.sectionHeading)
                .foregroundStyle(Tint.primaryText)
            ForEach(execution.disqualifyingCompensations, id: \.self) { compensation in
                Text(compensation)
                    .font(Typography.body)
                    .foregroundStyle(Ink.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        if let sideOrDirection = execution.sideOrDirection {
            summaryEntry(title: "Sides and direction", text: sideOrDirection)
        }
    }

    private func summaryEntry(title: String, text: String) -> some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            Text(title)
                .font(Typography.sectionHeading)
                .foregroundStyle(Tint.primaryText)
            Text(text)
                .font(Typography.body)
                .foregroundStyle(Ink.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

extension ExerciseDetailScreen {
    @ViewBuilder
    var instructionsLink: some View {
        if item.execution != nil {
            NavigationLink {
                ExerciseInstructionsScreen(item: item)
            } label: {
                HStack {
                    Text("How to perform")
                        .font(Typography.sectionHeading)
                        .foregroundStyle(Ink.primary)
                    Spacer()
                    Image(systemName: "arrow.up.right")
                        .font(Typography.sectionHeading)
                        .foregroundStyle(Ink.tertiary)
                        .accessibilityHidden(true)
                }
                .frame(minHeight: 56)
                .contentShape(Rectangle())
                .overlay(alignment: .top) { Surface.edge.frame(height: 0.5) }
                .overlay(alignment: .bottom) { Surface.edge.frame(height: 0.5) }
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens how-to-perform instructions")
            .accessibilityIdentifier("exercise-how-to-perform")
        }
    }
}

#Preview("Exercise instructions") {
    NavigationStack {
        ExerciseInstructionsScreen(
            exerciseName: "One-Arm Dumbbell Row (Hand on Bench)",
            execution: ExecutionInstructions(
                startingPosition: "Place one hand on a bench, keep both feet planted, and let the dumbbell hang straight down.",
                movement: "Pull the dumbbell toward the lower ribs without rotating the torso.",
                endpoint: "Finish the pull with the dumbbell beside the ribs.",
                returnPhase: "Lower the dumbbell under control until the arm is straight.",
                controlledJoints: "Keep the torso still and the supporting arm locked throughout.",
                supportAndPosture: "Keep the back flat and the head aligned with the spine.",
                disqualifyingCompensations: [
                    "Twisting the torso turns the row into a rotational pull.",
                    "Jerking the dumbbell with the hips turns the row into a cheat pull.",
                ],
                sideOrDirection: "Repeat on the other side."
            )
        )
    }
}
