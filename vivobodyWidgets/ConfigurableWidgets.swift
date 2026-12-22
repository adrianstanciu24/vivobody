//
//  ConfigurableWidgets.swift
//  vivobody
//
//  Per-placement exercise and routine selections resolved against the current App Group snapshot.
//

import AppIntents
import Charts
import SwiftUI
import VivoKit
import WidgetKit

struct ExerciseChoice: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Exercise"
    static let defaultQuery = ExerciseQuery()
    let id: String
    let name: String
    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)")
    }
}

struct ExerciseQuery: EntityStringQuery {
    func suggestedEntities() async throws -> [ExerciseChoice] {
        TrainingBoard.current.lifts.map { ExerciseChoice(id: $0.id, name: $0.name) }
    }

    func entities(for identifiers: [String]) async throws -> [ExerciseChoice] {
        try await suggestedEntities().filter { identifiers.contains($0.id) }
    }

    func entities(matching string: String) async throws -> [ExerciseChoice] {
        try await suggestedEntities().filter { $0.name.localizedCaseInsensitiveContains(string) }
    }
}

struct ExerciseSelection: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Exercise Progress"
    @Parameter(title: "Exercise") var exercise: ExerciseChoice?
}

struct RoutineSelection: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Quick Start"
    @Parameter(title: "Routine") var first: RoutineChoice?
}

struct SelectionEntry<Intent: WidgetConfigurationIntent>: TimelineEntry {
    let date = Date()
    let board: TrainingBoard
    let intent: Intent
}

struct SelectionProvider<Intent: WidgetConfigurationIntent>: AppIntentTimelineProvider {
    func placeholder(in _: Context) -> SelectionEntry<Intent> {
        .init(board: .sample, intent: Intent())
    }

    func snapshot(for configuration: Intent, in context: Context) async -> SelectionEntry<Intent> {
        .init(board: context.isPreview ? .sample : .current, intent: configuration)
    }

    func timeline(for configuration: Intent, in _: Context) async -> Timeline<SelectionEntry<Intent>> {
        Timeline(entries: [.init(board: .current, intent: configuration)], policy: .never)
    }
}

struct ExerciseWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: WidgetShared.exerciseKind, intent: ExerciseSelection.self, provider: SelectionProvider<ExerciseSelection>()) { entry in
            ExercisePlate(board: entry.board, selection: entry.intent.exercise?.id)
                .widgetBackground().widgetURL(URL(string: "vivobody://insights"))
        }
        .configurationDisplayName("Exercise Progress")
        .description("Choose a logged exercise to track its latest result and best.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct ExercisePlate: View {
    let board: TrainingBoard
    let selection: String?
    @Environment(\.widgetFamily) private var family
    var body: some View {
        let lift = selection == nil ? board.lifts.first : board.lifts.first { $0.id == selection }
        VStack(alignment: .leading, spacing: 4) {
            if let lift, let value = lift.values.last {
                let unit = WidgetFormat.weightUnit
                WidgetCardHeader(title: "Progress", timeframe: lift.date.formatted(.dateTime.month(.abbreviated).day()))
                Text(lift.name).poster(19)
                HStack(alignment: .firstTextBaseline) {
                    Text(lift.label(value, unit: unit)).poster(32)
                    if family == .systemMedium {
                        Text(lift.detail).notation()
                        Spacer()
                        Text("Best · \(lift.label(lift.best, unit: unit))").notation()
                    }
                }
                Chart(lift.values.indices, id: \.self) { i in
                    LineMark(x: .value("Session", i), y: .value("Result", lift.values[i]))
                    if i == lift.values.count - 1 {
                        PointMark(x: .value("Session", i), y: .value("Result", lift.values[i]))
                    }
                }.foregroundStyle(Tint.primary).chartXAxis(.hidden).chartYAxis(.hidden)
                    .chartYScale(domain: .automatic(includesZero: false)).padding(3)
                if family == .systemMedium, let first = lift.values.first, lift.values.count > 1 {
                    Text("\(value > first ? "+" : "")\(lift.label(value - first, unit: unit)) · \(lift.values.count) sessions").notation()
                }
            } else {
                WidgetCardHeader(title: "Progress", timeframe: "")
                Text(selection == nil ? "Log an exercise" : "Choose an exercise").poster(24)
            }
        }
    }
}

struct QuickWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: WidgetShared.quickKind, intent: RoutineSelection.self, provider: SelectionProvider<RoutineSelection>()) { entry in
            QuickPlate(board: entry.board, intent: entry.intent).widgetBackground()
        }
        .configurationDisplayName("Quick Start")
        .description("Launch a favorite routine or start empty.")
        .supportedFamilies([.accessoryCircular, .accessoryRectangular])
    }
}

struct QuickPlate: View {
    let board: TrainingBoard
    let intent: RoutineSelection
    @Environment(\.widgetFamily) private var family

    private var choice: RoutineChoice {
        let available = board.routines.map { RoutineChoice(id: $0.id.uuidString, name: $0.name) } + [.blank]
        guard let selected = intent.first else { return available[0] }
        return available.first { $0.id == selected.id } ?? .blank
    }

    var body: some View {
        let choice = choice
        Group {
            if family == .accessoryCircular {
                Image(systemName: "play.fill").accessibilityLabel(choice.name)
            } else {
                Label(choice.name, systemImage: "play.fill")
            }
        }
        .widgetURL(URL(string: "vivobody://start/" + choice.id))
    }
}
