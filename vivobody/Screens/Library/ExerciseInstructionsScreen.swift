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

    let demonstration: Demonstration?
    let involvement: Muscle.Involvement?
    @State private var showingTechnique = false

    init(item: ExerciseCatalogItem) {
        exerciseName = item.name
        execution = item.execution
        demonstration = item.catalogID.flatMap(Demonstration.init(rawValue:))
        involvement = demonstration == nil ? nil : item.muscleInvolvement
    }

    init(exerciseName: String, execution: ExecutionInstructions) {
        self.exerciseName = exerciseName
        self.execution = execution
        demonstration = nil
        involvement = nil
    }

    private var steps: [(title: String, text: String, id: String)] {
        guard let execution else { return [] }
        var rows = [
            ("Starting position", execution.startingPosition, "starting-position"),
            ("Movement", execution.movement, "movement"),
            ("Endpoint", execution.endpoint, "endpoint"),
        ]
        if let phase = execution.returnPhase {
            rows.append(("Return", phase, "return"))
        }
        rows.append(("Keep controlled", execution.controlledJoints, "controlled-joints"))
        rows.append(("Support and posture", execution.supportAndPosture, "support-posture"))
        if let side = execution.sideOrDirection {
            rows.append(("Sides and direction", side, "side-direction"))
        }
        return rows
    }

    var body: some View {
        if let demonstration, let involvement, execution != nil {
            MovementDemo(movement: demonstration, involvement: involvement, showingTechnique: $showingTechnique)
                .navigationTitle(exerciseName)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar(.hidden, for: .tabBar)
                .toolbarBackground(.hidden, for: .navigationBar)
                .sheet(isPresented: $showingTechnique) {
                    NavigationStack {
                        instructions
                            .toolbar {
                                ToolbarItem(placement: .confirmationAction) {
                                    Button("Done") { showingTechnique = false }
                                }
                            }
                    }
                    .presentationDetents([.medium, .large])
                    .presentationDragIndicator(.visible)
                }
        } else {
            instructions
        }
    }

    private var instructions: some View {
        ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: 0) {
                Text(exerciseName)
                    .font(Typography.display)
                    .foregroundStyle(Ink.primary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, Space.lg)

                ForEach(Array(steps.enumerated()), id: \.element.id) { index, step in
                    VStack(alignment: .leading, spacing: Space.sm) {
                        Text("\(String(format: "%02d", index + 1))  /  \(step.title.uppercased())")
                            .font(Typography.metricUnit)
                            .tracking(1)
                            .foregroundStyle(Tint.primaryText)
                            .accessibilityLabel(step.title)
                            .accessibilityAddTraits(.isHeader)
                        Text(step.text)
                            .font(Typography.body)
                            .foregroundStyle(Ink.primary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.vertical, Space.lg)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .overlay(alignment: .top) { Surface.edge.frame(height: 0.5) }
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("exercise-execution-\(step.id)")
                }

                if let execution, !execution.disqualifyingCompensations.isEmpty {
                    VStack(alignment: .leading, spacing: Space.sm) {
                        Label("COMMON MISTAKES", systemImage: "exclamationmark.triangle")
                            .font(Typography.metricUnit)
                            .tracking(1)
                            .foregroundStyle(Tint.primaryText)
                        ForEach(execution.disqualifyingCompensations, id: \.self) { compensation in
                            Text(compensation)
                                .font(Typography.body)
                                .foregroundStyle(Ink.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(.vertical, Space.lg)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .overlay(alignment: .top) { Surface.edge.frame(height: 0.5) }
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("exercise-execution-compensations")
                }
            }
            .padding(.top, Space.sm)
            .padding(.bottom, Space.section)
        }
        .contentMargins(.horizontal, Space.gutter, for: .scrollContent)
        .scrollBounceBehavior(.basedOnSize, axes: .vertical)
        .screenBackground()
        .navigationTitle("How to perform")
        .navigationBarTitleDisplayMode(.inline)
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
