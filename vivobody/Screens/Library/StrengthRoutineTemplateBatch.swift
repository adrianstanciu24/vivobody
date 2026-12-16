//
//  StrengthRoutineTemplateBatch.swift
//  vivobody
//
//  Revalidate catalog identity before changing any schedule in the shared context.
//

import Foundation
import SwiftData

enum RoutineSchedule {
    case add, replace, unscheduled
}

@MainActor
enum StrengthRoutineTemplateBatch {
    static func drafts(for plan: StrengthRoutinePlan, catalogItems: [ExerciseCatalogItem],
                       keeping previous: [StrengthRoutineSlotID: ExerciseDraft]) -> [StrengthRoutineSlotID: ExerciseDraft]
    {
        let items = Dictionary(grouping: catalogItems, by: \.catalogID)
        var result: [StrengthRoutineSlotID: ExerciseDraft] = [:]
        for slot in plan.days.flatMap(\.slots) {
            guard let choice = slot.exercise, let item = items[choice.catalogID]?.first else { continue }
            if let draft = previous[slot.id], draft.catalogItemID == item.id {
                result[slot.id] = draft
                continue
            }
            var draft = ExerciseDraft(from: item)
            draft.plannedSets = choice.prescription.sets
            if let reps = choice.prescription.targetReps {
                draft.plannedReps = reps
            }
            if let seconds = choice.prescription.targetDurationSeconds {
                draft.plannedDuration = TimeInterval(seconds)
            }
            // Match the manual picker: compatible history wins, the editable catalog seed is the fallback.
            draft.plannedWeight = draft.tracksResistance ? item.defaultWeightSeed : 0
            draft.hasStartingLoad = true
            result[slot.id] = draft
        }
        return result
    }

    static func save(_ plan: StrengthRoutinePlan, drafts: [StrengthRoutineSlotID: ExerciseDraft],
                     catalogItems: [ExerciseCatalogItem], availableEquipment: Set<Equipment>,
                     schedule: RoutineSchedule, existing: [WorkoutTemplate], in context: ModelContext) throws -> [WorkoutTemplate]
    {
        let items = Dictionary(grouping: catalogItems, by: \.catalogID)
        let start = (existing.map(\.sortOrder).max() ?? -1) + 1
        let templates = try plan.days.enumerated().map { offset, day in
            let exercises = try day.slots.map { slot -> ExerciseDraft in
                guard let choice = slot.exercise, let matches = items[choice.catalogID], matches.count == 1,
                      let item = matches.first, !item.isUserCreated, item.modality.supportsHardSetAnalytics,
                      StrengthRoutinePolicy.allowsEquipment(item.equipment, selectedEquipment: availableEquipment),
                      CatalogData.record(forCatalogID: choice.catalogID) != nil,
                      let draft = drafts[slot.id], draft.catalogItemID == item.id, draft.catalogID == choice.catalogID
                else { throw StrengthRoutineSaveFailure.catalogChanged }
                return draft
            }
            let template = WorkoutTemplate(name: day.title, sortOrder: start + offset)
            if schedule != .unscheduled {
                template.scheduledWeekdays = [day.weekday.calendarValue]
            }
            for (index, exercise) in exercises.enumerated() {
                template.exercises.append(exercise.makeTemplateExercise(sortOrder: index))
            }
            return template
        }
        let replaced = schedule == .replace ? existing.filter(\.isScheduled) : []
        for template in replaced {
            template.scheduledWeekdays = []
        }
        templates.forEach(context.insert)
        try context.saveOrRollback()
        WidgetSnapshotWriter.writeAll(in: context)
        (templates + replaced).forEach(SpotlightIndexer.index)
        return templates
    }
}

enum StrengthRoutineSaveFailure: UserFacingSaveError {
    case catalogChanged

    var errorDescription: String? {
        "An exercise changed while this routine was open. Rebuild the draft and try again."
    }
}
