//
//  TemplateDetailScreen.swift
//  vivobody
//
//  Today uses live edits so a start always picks up the displayed plan.
//

import SwiftUI
import VivoKit

struct TemplateDetailScreen: View {
    let template: WorkoutTemplate
    @Bindable var appState: AppState
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let active = appState.workout.activeSession != nil
        TemplateLiveEditorScreen(template: template, preview: true)
            .navigationTitle("Workout")
            .navigationBarTitleDisplayMode(.inline)
            .safeAreaBar(edge: .bottom) {
                PrimaryActionButton(instrument: true, title: active ? "Resume workout" : "Start workout",
                                    accent: Ink.studio, feedback: {
                                        if active {
                                            Haptics.soft(playsSound: false)
                                        } else {
                                            Haptics.crescendo(sound: .commit)
                                        }
                                    }) {
                    appState.workout.startWorkoutFromTemplate(template)
                    if appState.workout.activeSession != nil {
                        dismiss()
                    }
                }
                .disabled(template.exercises.isEmpty && !active)
                .padding(.horizontal, Space.gutter)
                .padding(.vertical, Space.sm)
            }
    }
}
