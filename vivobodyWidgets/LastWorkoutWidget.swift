//
//  LastWorkoutWidget.swift
//  vivobody
//
//  Time since the most recent workout, for the Lock Screen.
//

import SwiftUI
import VivoKit
import WidgetKit

struct LastWorkoutWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "vivobody.lastWorkout", provider: boardProvider) { entry in
            Group {
                if let date = entry.snapshot.lastWorkout {
                    Text("Last trained \(date, style: .relative) ago")
                } else {
                    Text("No workouts yet")
                }
            }.widgetBackground().widgetURL(URL(string: "vivobody://insights"))
        }
        .configurationDisplayName("Last Workout")
        .description("Time since your most recent workout.")
        .supportedFamilies([.accessoryRectangular, .accessoryInline])
    }
}
