//
//  WidgetIntents.swift
//  vivobody
//
//  App Intents shared by the widget extension and the app. The extension
//  only builds intent values for its buttons and controls; `perform()`
//  always runs in the app process, where the registered
//  WorkoutIntentActions route the request to the app's workout session.
//

#if os(iOS)
    import AppIntents
    import Foundation

    /// App-provided entry points for the shared intents. The app registers one
    /// value with `AppDependencyManager` at launch; VivoKit stays free of app
    /// and persistence types.
    public struct WorkoutIntentActions: Sendable {
        public let startRoutine: @MainActor @Sendable (UUID?) async -> Void
        public let changeRest: @MainActor @Sendable (Bool, Double) async -> Void
        public let startTodaysWorkout: @MainActor @Sendable () async -> Void
        public let completeActiveSet: @MainActor @Sendable () async -> Void

        public init(
            startRoutine: @escaping @MainActor @Sendable (UUID?) async -> Void,
            changeRest: @escaping @MainActor @Sendable (Bool, Double) async -> Void,
            startTodaysWorkout: @escaping @MainActor @Sendable () async -> Void,
            completeActiveSet: @escaping @MainActor @Sendable () async -> Void
        ) {
            self.startRoutine = startRoutine
            self.changeRest = changeRest
            self.startTodaysWorkout = startTodaysWorkout
            self.completeActiveSet = completeActiveSet
        }
    }

    public struct StartTodaysWorkoutIntent: AppIntent {
        public nonisolated static let title: LocalizedStringResource = "Start Workout"
        public nonisolated static let description = IntentDescription("Start the workout scheduled for today in vivobody.")
        public nonisolated static var supportedModes: IntentModes {
            .foreground(.immediate)
        }

        @Dependency private var actions: WorkoutIntentActions

        public init() {}

        @MainActor
        public func perform() async throws -> some IntentResult {
            await actions.startTodaysWorkout()
            return .result()
        }
    }

    /// Runs in the app process without opening the app, so a Live Activity tap
    /// completes the set while the user stays where they are. Hidden from
    /// Shortcuts and Siri, where it would log a set the user cannot see.
    public struct CompleteActiveSetIntent: LiveActivityIntent {
        public nonisolated static let title: LocalizedStringResource = "Complete Set"
        public nonisolated static let description = IntentDescription("Complete the current vivobody workout set.")
        public nonisolated static let isDiscoverable = false
        public nonisolated static var supportedModes: IntentModes {
            .background
        }

        @Dependency private var actions: WorkoutIntentActions

        public init() {}

        @MainActor
        public func perform() async throws -> some IntentResult {
            await actions.completeActiveSet()
            return .result()
        }
    }

    public struct RoutineChoice: AppEntity {
        public static let typeDisplayRepresentation: TypeDisplayRepresentation = "Routine"
        public static let defaultQuery = RoutineQuery()
        public var id: String
        public var name: String
        public var displayRepresentation: DisplayRepresentation {
            DisplayRepresentation(title: "\(name)")
        }

        public init(id: String, name: String) {
            self.id = id
            self.name = name
        }

        public static let blank = RoutineChoice(id: "blank", name: "Empty workout")
    }

    public struct RoutineQuery: EntityQuery {
        public init() {}
        public func suggestedEntities() async throws -> [RoutineChoice] {
            [.blank] + TrainingBoard.current.routines.map { RoutineChoice(id: $0.id.uuidString, name: $0.name) }
        }

        public func entities(for identifiers: [String]) async throws -> [RoutineChoice] {
            let options = try await suggestedEntities()
            return identifiers.compactMap { id in options.first { $0.id == id } }
        }
    }

    public struct StartRoutineIntent: AppIntent {
        public static let title: LocalizedStringResource = "Start Routine"
        public static var supportedModes: IntentModes {
            .foreground(.immediate)
        }

        @Parameter(title: "Routine") public var routine: RoutineChoice
        @Dependency private var actions: WorkoutIntentActions
        public init() {}
        public init(_ choice: RoutineChoice) {
            routine = choice
        }

        @MainActor public func perform() async throws -> some IntentResult {
            if routine.id == RoutineChoice.blank.id {
                await actions.startRoutine(nil)
            } else if let id = UUID(uuidString: routine.id) {
                await actions.startRoutine(id)
            }
            return .result()
        }
    }

    public struct ChangeRestIntent: LiveActivityIntent {
        public static let title: LocalizedStringResource = "Adjust Rest"
        public static let isDiscoverable = false
        public static var supportedModes: IntentModes {
            .background
        }

        @Parameter(title: "Extend") public var extend: Bool
        @Parameter(title: "Deadline") public var deadline: Double
        @Dependency private var actions: WorkoutIntentActions
        public init() {}
        public init(extend: Bool, end: Date) {
            self.extend = extend
            deadline = end.timeIntervalSinceReferenceDate
        }

        @MainActor public func perform() async throws -> some IntentResult {
            await actions.changeRest(extend, deadline)
            return .result()
        }
    }
#endif
