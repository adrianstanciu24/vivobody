//
//  EditorCancelButton.swift
//  vivobody
//
//  Cancel toolbar button for modal editors that hold a value-type draft.
//  With unsaved changes it asks before discarding; with none it leaves at
//  once. Hosts pair it with `.interactiveDismissDisabled(hasChanges)` so a
//  swipe can't skip the question.
//

import SwiftUI
import VivoKit

struct EditorCancelButton: View {
    let hasChanges: Bool
    var iconOnly = false
    let onDiscard: () -> Void

    @State private var isConfirmingDiscard = false

    var body: some View {
        Button {
            if hasChanges {
                isConfirmingDiscard = true
            } else {
                onDiscard()
            }
        } label: {
            if iconOnly {
                Label("Cancel", systemImage: "xmark").labelStyle(.iconOnly)
            } else {
                Text("Cancel")
            }
        }
        .confirmationDialog(
            "Discard changes?",
            isPresented: $isConfirmingDiscard,
            titleVisibility: .visible
        ) {
            Button("Discard changes", role: .destructive, action: onDiscard)
            Button("Keep editing", role: .cancel) {}
        }
    }
}

extension View {
    func composerToolbar(
        title: String, hasChanges: Bool, canSave: Bool,
        actionLabel: String = "Save", inputLabels: [String] = ["Save"],
        onDiscard: @escaping () -> Void, onSave: @escaping () -> Void
    ) -> some View {
        navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text(title.uppercased())
                        .font(.system(.title2, weight: .bold))
                        .tracking(-0.8)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .accessibilityLabel(title)
                        .accessibilityAddTraits(.isHeader)
                }
                ToolbarItem(placement: .cancellationAction) {
                    EditorCancelButton(hasChanges: hasChanges, iconOnly: true, onDiscard: onDiscard)
                        .tint(Ink.primary)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(actionLabel, systemImage: "checkmark", action: onSave)
                        .labelStyle(.iconOnly)
                        .buttonStyle(.glassProminent)
                        .tint(canSave ? Tint.primary : Surface.cardTint)
                        .foregroundStyle(canSave ? Tint.onAccent : Ink.secondary)
                        .disabled(!canSave)
                        .accessibilityInputLabels(inputLabels)
                }
            }
    }
}
