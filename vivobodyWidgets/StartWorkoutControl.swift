//
//  StartWorkoutControl.swift
//  vivobodyWidgets
//
//  A Control Center / Lock Screen / Action Button control that
//  starts today's workout. Reuses the existing StartTodaysWorkoutIntent
//  (shared WidgetIntents), which opens the app and starts the workout
//  there. On iPhone 16+ the user assigns this in
//  Settings > Action Button > Control.
//

import AppIntents
import SwiftUI
import VivoKit
import WidgetKit

struct StartWorkoutControl: ControlWidget {
    static let kind = WidgetShared.startWorkoutControlKind

    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: Self.kind) {
            ControlWidgetButton(action: StartTodaysWorkoutIntent()) {
                Label("Start Workout", systemImage: "figure.run")
            }
        }
        .displayName("Start Workout")
        .description("Start today's vivobody workout.")
    }
}

struct EmptyWorkoutControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "vivobody.emptyWorkout") {
            ControlWidgetButton(action: StartRoutineIntent(.blank)) {
                Label("Empty Workout", systemImage: "plus")
            }
        }
        .displayName("Empty Workout")
        .description("Start without a routine.")
    }
}

struct FavoriteConfiguration: ControlConfigurationIntent {
    static let title: LocalizedStringResource = "Favorite Routine"
    @Parameter(title: "Routine") var routine: RoutineChoice?
}

struct FavoriteControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        AppIntentControlConfiguration(kind: "vivobody.favoriteWorkout", intent: FavoriteConfiguration.self) { configuration in
            let choice = configuration.routine ?? .blank
            ControlWidgetButton(action: StartRoutineIntent(choice)) {
                Label(choice.name, systemImage: "dumbbell.fill")
            }
        }
        .displayName("Favorite Routine")
        .description("Start a saved routine.")
    }
}
