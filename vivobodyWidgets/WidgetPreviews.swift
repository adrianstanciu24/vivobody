//
//  WidgetPreviews.swift
//  vivobodyWidgets
//
//  Xcode previews for the widget family layouts and Live Activity
//  states. Timeline providers also expose placeholders; these previews
//  make the high-value sizes quick to inspect during UI iteration.
//

import SwiftUI
import VivoKit
import WidgetKit

#Preview("TodayWidget Small", as: .systemSmall) {
    TodayWidget()
} timeline: {
    SnapshotEntry(date: .now, snapshot: TrainingBoard.sample)
}

#Preview("TodayWidget Medium", as: .systemMedium) {
    TodayWidget()
} timeline: {
    SnapshotEntry(date: .now, snapshot: TrainingBoard.sample)
}

#Preview("TodayWidget Large", as: .systemLarge) {
    TodayWidget()
} timeline: {
    SnapshotEntry(date: .now, snapshot: TrainingBoard.sample)
}

#Preview("HeatWidget Small", as: .systemSmall) {
    HeatWidget()
} timeline: {
    SnapshotEntry(date: .now, snapshot: TrainingBoard.sample)
}

#Preview("HeatWidget Large", as: .systemLarge) {
    HeatWidget()
} timeline: {
    SnapshotEntry(date: .now, snapshot: TrainingBoard.sample)
}

#Preview("MonthWidget Small", as: .systemSmall) {
    MonthWidget()
} timeline: {
    SnapshotEntry(date: .now, snapshot: ConsistencySnapshot.placeholder)
}

#Preview("MonthWidget Medium", as: .systemMedium) {
    MonthWidget()
} timeline: {
    SnapshotEntry(date: .now, snapshot: ConsistencySnapshot.placeholder)
}

#Preview("SignalWidget Small", as: .systemSmall) {
    SignalWidget()
} timeline: {
    SnapshotEntry(date: .now, snapshot: TrainingBoard.sample)
}

#Preview("SignalWidget Medium", as: .systemMedium) {
    SignalWidget()
} timeline: {
    SnapshotEntry(date: .now, snapshot: TrainingBoard.sample)
}

#Preview("RecordWidget Small", as: .systemSmall) {
    RecordWidget()
} timeline: {
    SnapshotEntry(date: .now, snapshot: TrainingBoard.sample)
}

#Preview("PrintWidget Small", as: .systemSmall) {
    PrintWidget()
} timeline: {
    SnapshotEntry(date: .now, snapshot: TrainingBoard.sample)
}

#Preview("ExerciseWidget Small", as: .systemSmall) {
    ExerciseWidget()
} timeline: {
    SelectionEntry(board: .sample, intent: ExerciseSelection())
}

#Preview("ExerciseWidget Medium", as: .systemMedium) {
    ExerciseWidget()
} timeline: {
    SelectionEntry(board: .sample, intent: ExerciseSelection())
}

#Preview("Live Activity Rest") {
    ActiveWorkoutActivityView(
        state: WorkoutActivityAttributes.ContentState(
            exerciseName: "Barbell Bench Press",
            exerciseIndex: 0,
            setNumber: 3,
            plannedSets: 5,
            setSpec: "225 x 5",
            isResting: true,
            restEndsAt: Date().addingTimeInterval(83),
            restDuration: 120,
            totalVolume: 8420,
            totalSetsCompleted: 12,
            isExerciseComplete: false
        )
    )
    .background(Color.black)
}

#Preview("Live Activity Rest Over") {
    ActiveWorkoutActivityView(
        state: WorkoutActivityAttributes.ContentState(
            exerciseName: "Barbell Bench Press",
            exerciseIndex: 0,
            setNumber: 3,
            plannedSets: 5,
            setSpec: "225 x 5",
            isResting: true,
            restEndsAt: Date().addingTimeInterval(-5),
            restDuration: 120,
            totalVolume: 8420,
            totalSetsCompleted: 12,
            isExerciseComplete: false
        ),
        isStale: true
    )
    .background(Color.black)
}

#Preview("Live Activity Set") {
    ActiveWorkoutActivityView(
        state: WorkoutActivityAttributes.ContentState(
            exerciseName: "Barbell Bench Press",
            exerciseIndex: 0,
            setNumber: 3,
            plannedSets: 5,
            setSpec: "225 x 5",
            isResting: false,
            restEndsAt: nil,
            restDuration: 120,
            totalVolume: 8420,
            totalSetsCompleted: 12,
            isExerciseComplete: false
        )
    )
    .background(Color.black)
}

#Preview("Live Activity Complete") {
    ActiveWorkoutActivityView(
        state: WorkoutActivityAttributes.ContentState(
            exerciseName: "Side Plank",
            exerciseIndex: 2,
            setNumber: 3,
            plannedSets: 3,
            setSpec: "45s",
            isResting: false,
            restEndsAt: nil,
            restDuration: 120,
            totalVolume: 3414,
            totalSetsCompleted: 10,
            isExerciseComplete: true
        )
    )
    .background(Color.black)
}
