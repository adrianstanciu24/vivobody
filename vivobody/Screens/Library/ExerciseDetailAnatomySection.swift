//
//  ExerciseDetailAnatomySection.swift
//  vivobody
//
//  Coordinates the interactive anatomy portrait, muscle selection and the exercise role breakdown.
//

import SceneKit
import SwiftUI
import VivoKit

struct ExercisePortrait: View {
    let involvement: Muscle.Involvement
    let compact: Bool
    @Binding var selected: Muscle?
    @Environment(\.displayScale) private var displayScale
    @State private var zoom: AnatomyZoom?
    @State private var portraitVisible = true

    private var targets: Muscle.Involvement {
        guard let selected else { return involvement }
        return .init(contributions: [.init(muscle: selected, role: .primary)])
    }

    var body: some View {
        let muscles = targets
        // The thermal shader brightens low signals with a square-root ramp.
        let channels = muscles.anatomyNodeChannels.mapValues {
            MuscleMapChannels(intensity: pow($0.intensity, 3))
        }
        let framing = ThermalFocus.Pose.framing(muscles)
        let initial = AnatomyZoom(position: SCNVector3(framing.x, framing.y, 0), field: framing.field)
        let camera = Binding(get: { zoom ?? initial }, set: { zoom = $0 })
        let crop = zoom?.pose ?? framing
        let pose = ThermalFocus.Pose(angle: framing.angle, y: crop.y, field: crop.field, x: crop.x)
        return GeometryReader { proxy in
            let height = proxy.size.height
            if portraitVisible {
                RotatableBodyModel(
                    renderHeight: height, channels: channels,
                    thermal: ThermalFocus(pose: pose, exerciseID: nil, history: true, pick: nil, timeline: true),
                    onPick: { hit in
                        Haptics.selection()
                        selected = hit?.muscle == selected ? nil : hit?.muscle
                    }, anatomyZoom: camera
                )
                .frame(height: height)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Muscles used")
                .accessibilityValue(selected?.displayName ?? involvement.primary.map(\.displayName).joined(separator: ", "))
                .accessibilityHint("Choose a muscle in the list below.")
                .background {
                    GeometryReader { bounds in
                        Rectangle().fill(.white)
                            .colorEffect(ShaderLibrary.graphite(.float2(bounds.size), .float(displayScale)))
                    }
                    .padding(.top, -160)
                    .allowsHitTesting(false)
                }
                .mask(alignment: .bottom) {
                    LinearGradient(stops: [.init(color: .white, location: 0.77), .init(color: .clear, location: 1)],
                                   startPoint: .top, endPoint: .bottom)
                        .padding(.top, -160)
                }
                .overlay(alignment: .bottom) {
                    HStack {
                        if let selected {
                            Button {
                                self.selected = nil
                            } label: {
                                Label(selected.displayName, systemImage: "xmark.circle.fill")
                                    .font(Typography.headline)
                                    .padding(.horizontal, Space.md)
                                    .frame(minHeight: Space.tapMin)
                                    .background(.black.opacity(0.78), in: Capsule())
                            }
                            .accessibilityHint("Show all exercise muscles")
                        } else {
                            Text("Drag to rotate · Pinch to zoom")
                                .font(Typography.caption)
                                .foregroundStyle(Ink.secondary)
                        }
                        Spacer()
                        Button {
                            Haptics.selection()
                            zoom = camera.wrappedValue.enlarged ? AnatomyZoom() : (initial.enlarged ? nil : .portrait)
                        } label: {
                            Image(systemName: camera.wrappedValue.enlarged ? "arrow.up.left.and.arrow.down.right" : "viewfinder")
                                .frame(width: Space.tapMin, height: Space.tapMin)
                                .background(.black.opacity(0.55), in: Circle())
                                .overlay(Circle().strokeBorder(Ink.studio.opacity(0.4)))
                        }
                        .accessibilityLabel(camera.wrappedValue.enlarged ? "Show full body" : "Zoom in")
                    }
                    .foregroundStyle(Ink.studio)
                    .buttonStyle(.plain)
                    .padding(.horizontal, Space.gutter)
                    .padding(.bottom, Space.md)
                }
            }
        }
        .containerRelativeFrame(.vertical) { height, _ in
            min(compact ? 320 : 560, max(205, height * (compact ? 0.39 : 0.49)))
        }
        .padding(.horizontal, -Space.gutter)
        .onDisappear { portraitVisible = false }
        .onAppear { portraitVisible = true }
        .onChange(of: selected) { zoom = nil }
    }
}

struct ExerciseDetailAnatomySection: View {
    let involvement: Muscle.Involvement
    @Binding var selected: Muscle?
    @State private var expanded = false

    var body: some View {
        if !involvement.isEmpty {
            let primary = involvement.primary
            let supporting = involvement.secondary.count + involvement.stabilizers.count
            Button {
                expanded.toggle()
                if !expanded {
                    selected = nil
                }
            } label: {
                HStack(spacing: Space.md) {
                    Circle().fill(Tint.primaryText).frame(width: 9, height: 9)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(primary.isEmpty ? "Muscle involvement" : primary.map(\.displayName).joined(separator: " · "))
                            .font(Typography.sectionHeading)
                            .foregroundStyle(Ink.primary)
                        if supporting > 0 {
                            Text("+ \(CountLabel.string(supporting, "supporting muscle"))")
                                .font(Typography.caption)
                                .foregroundStyle(Ink.secondary)
                        }
                    }
                    Spacer()
                    Image(systemName: expanded ? "chevron.down" : "chevron.right")
                        .foregroundStyle(Ink.secondary)
                        .accessibilityHidden(true)
                }
                .frame(minHeight: Space.tapMin)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("exercise-muscle-summary")
            .accessibilityValue(expanded ? "Expanded" : "Collapsed")
            if expanded {
                VStack(alignment: .leading, spacing: Space.md) {
                    anatomyRoleRow(role: .primary, muscles: primary)
                    anatomyRoleRow(role: .secondary, muscles: involvement.secondary)
                    anatomyRoleRow(role: .stabilizer, muscles: involvement.stabilizers)
                    let unvisualizedMuscles = involvement.contributions.map(\.muscle).filter { !$0.isVisualized }
                    if involvement.secondary.contains(.adductorMagnus) {
                        DisclosureGroup {
                            Text("Highlighting shows participation, not equal loading throughout adductor magnus. For example, its back portion contributes during hip extension.")
                                .font(Typography.caption)
                                .foregroundStyle(Ink.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        } label: {
                            Text("About adductor magnus")
                                .foregroundStyle(Ink.primary)
                                .frame(minHeight: 44)
                        }
                        .font(Typography.caption)
                    }

                    if !unvisualizedMuscles.isEmpty {
                        Text(
                            "Not shown on the body model: "
                                + unvisualizedMuscles.map(\.displayName).joined(separator: " · ")
                                + ". These muscles still count toward your training."
                        )
                        .font(Typography.caption)
                        .foregroundStyle(Ink.quaternary)
                        .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func anatomyRoleRow(role: MuscleRole, muscles: [Muscle]) -> some View {
        if !muscles.isEmpty {
            ExerciseAnatomyRoleRow(role: role, muscles: muscles, selected: $selected)
        }
    }
}
