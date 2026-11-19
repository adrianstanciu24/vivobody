//
//  MuscleInvolvementEditorSheet.swift
//  vivobody
//
//  Focused editor for the categorical muscle roles stored on a
//  catalog exercise. Primary and secondary roles drive hard-set
//  analytics; stabilizers earn one tenth of primary credit. Changes apply
//  only when Done is tapped.
//

import SwiftUI
import VivoKit

struct MuscleInvolvementEditorSheet: View {
    let onApply: ([String: Double]) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var snapshot: [String: Double]
    private let initialSnapshot: [String: Double]

    init(
        initialSnapshot: [String: Double],
        onApply: @escaping ([String: Double]) -> Void
    ) {
        _snapshot = State(initialValue: initialSnapshot)
        self.initialSnapshot = initialSnapshot
        self.onApply = onApply
    }

    private var hasChanges: Bool {
        snapshot != initialSnapshot
    }

    private var involvement: Muscle.Involvement {
        Muscle.Involvement(snapshot: snapshot)
    }

    /// Authored exercises need at least one force-producing primary muscle.
    private var canApply: Bool {
        !involvement.isEmpty && involvement.hasPrimary
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.section) {
                    Text("Choose each muscle's role. Primary muscles receive full training credit, secondary muscles half, and stabilizers one tenth.")
                        .font(Typography.body)
                        .foregroundStyle(Ink.tertiary)
                        .fixedSize(horizontal: false, vertical: true)

                    ForEach(MuscleGroup.allCases, id: \.self) { group in
                        muscleGroupSection(group)
                    }

                    if involvement.isEmpty {
                        Text("Choose at least one muscle.")
                            .font(Typography.body)
                            .foregroundStyle(Tint.danger)
                    } else if !involvement.hasPrimary {
                        Text("Choose at least one Primary muscle.")
                            .font(Typography.body)
                            .foregroundStyle(Tint.danger)
                    }
                }
                .padding(.top, Space.md)
                .padding(.bottom, Space.xxl)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .contentMargins(.horizontal, Space.gutter, for: .scrollContent)
            .screenBackground()
            .navigationTitle("Muscles Worked")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    EditorCancelButton(hasChanges: hasChanges) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        onApply(involvement.snapshot)
                        Haptics.thunk()
                        dismiss()
                    }
                    .disabled(!canApply)
                    .bold()
                }
            }
        }
        .interactiveDismissDisabled(hasChanges)
    }

    private func muscleGroupSection(_ group: MuscleGroup) -> some View {
        VStack(alignment: .leading, spacing: Space.sm) {
            Text(group.displayName)
                .sectionLabelStyle(Opacity.medium)

            VStack(spacing: 0) {
                ForEach(muscles(in: group), id: \.self) { muscle in
                    muscleRow(muscle)
                    if muscle != muscles(in: group).last {
                        SectionDivider()
                    }
                }
            }
            .padding(.horizontal, Space.lg)
            .background {
                RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
                    .fill(Surface.cardTint)
            }
        }
    }

    private func muscleRow(_ muscle: Muscle) -> some View {
        HStack(spacing: Space.md) {
            Text(muscle.displayName)
                .font(Typography.body)
                .foregroundStyle(Ink.secondary)

            Spacer(minLength: Space.sm)

            Menu {
                Button {
                    Haptics.selection()
                    setRole(nil, for: muscle)
                } label: {
                    if role(for: muscle) == nil {
                        Label("None", systemImage: "checkmark")
                    } else {
                        Text("None")
                    }
                }

                ForEach(MuscleRole.allCases, id: \.self) { role in
                    Button {
                        Haptics.selection()
                        setRole(role, for: muscle)
                    } label: {
                        if role == self.role(for: muscle) {
                            Label(role.displayName, systemImage: "checkmark")
                        } else {
                            Text(role.displayName)
                        }
                    }
                }
            } label: {
                // Chrome stays outside the label: UIKit re-hosts the label
                // during the menu-dismiss transition, and an in-label capsule
                // fill renders as a stretched rectangle until it settles.
                // Hidden templates reserve the widest role's width so the
                // button never animates a resize (which clips the text).
                ZStack {
                    ForEach(MuscleRole.allCases, id: \.self) { role in
                        Text(role.displayName).hidden()
                    }
                    Text(role(for: muscle)?.displayName ?? "None")
                        .foregroundStyle(role(for: muscle) == nil ? Ink.quaternary : Ink.primary)
                }
                .font(Typography.sectionLabel)
                .padding(.horizontal, Space.md)
                .frame(minHeight: 44)
                .contentShape(Capsule())
            }
            .background {
                Capsule()
                    .fill(role(for: muscle) == nil ? Surface.cardTint : Tint.inProgress.opacity(0.18))
            }
            .accessibilityLabel("\(muscle.displayName) involvement")
            .accessibilityValue(role(for: muscle)?.displayName ?? "None")
        }
        .frame(minHeight: 60)
    }

    private func muscles(in group: MuscleGroup) -> [Muscle] {
        Muscle.allCases.filter { $0.group == group }
    }

    private func role(for muscle: Muscle) -> MuscleRole? {
        involvement.roles[muscle]
    }

    private func setRole(_ role: MuscleRole?, for muscle: Muscle) {
        if let role {
            snapshot[muscle.rawValue] = role.snapshotValue
        } else {
            snapshot.removeValue(forKey: muscle.rawValue)
        }
    }
}
