//
//  CustomExerciseBasicsSection.swift
//  vivobody
//
//  Basics section for custom-exercise authorship: name, browse group,
//  explicit muscle roles, and equipment, with validation-ready anchors.
//

import SwiftUI
import VivoKit

struct CustomExerciseBasicsSection: View {
    @Binding var draft: CatalogDraft
    let validation: CatalogDraftValidation
    let showsValidationErrors: Bool
    let nameFieldFocus: FocusState<Bool>.Binding
    let sourceName: String?
    let onPresentMuscleEditor: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Space.md) {
            nameField
                .id(CatalogDraftValidation.Anchor.name)
            if showsValidationErrors, validation.isNameEmpty {
                CustomExerciseValidationMessage(message: "Enter an exercise name.")
            }
            ExerciseFieldHeading(title: "Muscles & equipment")
            muscleGroupField
            muscleInvolvementField
                .id(CatalogDraftValidation.Anchor.muscles)
            equipmentField
        }
    }

    private var nameField: some View {
        VStack(alignment: .leading, spacing: Space.sm) {
            HStack {
                Text(sourceName == nil ? "Name" : "Name of copy").panelLegendType()
                Spacer()
                Image(systemName: "pencil").accessibilityHidden(true)
            }
            TextField("", text: $draft.name, prompt: Text("e.g. Bulgarian Split Squat")
                .foregroundStyle(.black.opacity(0.65)), axis: .vertical)
                .font(Typography.display)
                .tracking(-1.3)
                .lineLimit(1 ... 5)
                .focused(nameFieldFocus)
                .submitLabel(.done)
                .onSubmit { nameFieldFocus.wrappedValue = false }
                .frame(minHeight: Space.tapMin)
                .accessibilityLabel("Name")
            Rectangle().frame(height: 1)
            if let sourceName {
                Text("This copy starts a new history. Past workouts stay with \(sourceName).")
                    .font(Typography.sectionLabel)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .foregroundStyle(.black)
        .tint(.black)
        .padding(.vertical, Space.lg)
        .padding(.horizontal, Space.gutter)
        .background {
            Tint.primary
            PrintGrain()
        }
        .contentShape(Rectangle())
        .onTapGesture { nameFieldFocus.wrappedValue = true }
        .padding(.horizontal, -Space.gutter)
    }

    private var muscleGroupField: some View {
        CustomExerciseChoiceRow(
            title: "Muscle group",
            value: draft.group.displayName,
            selection: Binding(
                get: { draft.group },
                set: { draft.selectMuscleGroup($0) }
            ),
            options: MuscleGroup.allCases,
            label: { $0.displayName }
        )
    }

    private var muscleInvolvementField: some View {
        VStack(alignment: .leading, spacing: Space.sm) {
            CustomExercisePickerRow(
                title: "Muscles worked",
                subtitle: draft.muscleSummary
            ) {
                onPresentMuscleEditor()
            }

            if showsValidationErrors, !validation.hasValidMuscleRoles {
                CustomExerciseValidationMessage(
                    message: "Choose a Primary muscle in the selected muscle group."
                )
            }
        }
    }

    private var equipmentField: some View {
        CustomExerciseChoiceRow(
            title: "Equipment",
            value: draft.equipment.displayName,
            selection: Binding(
                get: { draft.equipment },
                set: { draft.selectEquipment($0) }
            ),
            options: Equipment.allCases,
            label: { $0.displayName }
        )
    }
}
