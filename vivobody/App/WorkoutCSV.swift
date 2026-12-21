//
//  WorkoutCSV.swift
//  vivobody
//
//  A separate model context keeps large archive exports off the workout UI.
//

import SwiftData
import SwiftUI
import UniformTypeIdentifiers
import VivoKit

nonisolated struct WorkoutCSVDocument: FileDocument {
    static let readableContentTypes: [UTType] = [.commaSeparatedText]
    let data: Data

    init(data: Data) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        guard let contents = configuration.file.regularFileContents else { throw CocoaError(.fileReadCorruptFile) }
        data = contents
    }

    func fileWrapper(configuration _: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

@ModelActor
actor WorkoutCSV {
    @concurrent
    static func export(container: ModelContainer, unit: WeightUnit) async throws -> Data? {
        try await WorkoutCSV(modelContainer: container).makeData(unit: unit)
    }

    private func makeData(unit: WeightUnit) throws -> Data? {
        let request = FetchDescriptor<WorkoutSession>(
            predicate: #Predicate { $0.completedAt != nil },
            sortBy: [SortDescriptor(\.startedAt)]
        )
        let header = "workout_id,workout,started_at,finished_at,workout_seconds,exercise_number,exercise,load_mode,set_number,weight,unit,reps,set_seconds,reps_in_reserve\r\n"
        var data = Data(header.utf8)
        try modelContext.enumerate(request, batchSize: 50) { session in
            try Task.checkCancellation()
            guard let end = session.completedAt else { return }
            let workout = [
                session.id.uuidString, Self.cell(session.routineName ?? ""),
                session.startedAt.ISO8601Format(), end.ISO8601Format(),
                String(Int(end.timeIntervalSince(session.startedAt).rounded())),
            ]
            for (index, exercise) in session.orderedExercises.enumerated() {
                let prefix = workout + [String(index + 1), Self.cell(exercise.name), exercise.loadModeRaw]
                let timed = exercise.trackingMode == .duration
                for (ordinal, set) in exercise.orderedSets.enumerated() where set.isCompleted {
                    let weight = WeightFormatter.toDisplay(set.weight, unit: unit)
                    let fields = [
                        String(ordinal + 1),
                        exercise.tracksResistance ? String((weight * 1000).rounded() / 1000) : "",
                        exercise.tracksResistance ? unit.rawValue : "",
                        timed ? "" : String(set.reps),
                        timed ? String(set.duration) : "",
                        exercise.tracksRIR && set.rirLogged ? String(set.repsInReserve) : "",
                    ]
                    data.append(contentsOf: ((prefix + fields).joined(separator: ",") + "\r\n").utf8)
                }
            }
        }
        return data.count > header.utf8.count ? data : nil
    }

    private static func cell(_ text: String) -> String {
        // CSV quoting alone doesn't stop spreadsheet apps evaluating a custom name as a formula.
        let first = text.trimmingCharacters(in: .whitespacesAndNewlines).first
        let prefix = first.map { "=+-@".contains($0) } == true ? "'" : ""
        return "\"" + prefix + text.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }
}
