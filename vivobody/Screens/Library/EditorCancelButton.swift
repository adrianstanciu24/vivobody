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

struct EditorCancelButton: View {
    let hasChanges: Bool
    let onDiscard: () -> Void

    @State private var isConfirmingDiscard = false

    var body: some View {
        Button("Cancel") {
            if hasChanges {
                isConfirmingDiscard = true
            } else {
                onDiscard()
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
