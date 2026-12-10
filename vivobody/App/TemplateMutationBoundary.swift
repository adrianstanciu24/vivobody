//
//  TemplateMutationBoundary.swift
//  vivobody
//
//  Transaction boundary for creating, editing, and deleting workout
//  templates. Each operation commits once through saveOrRollback, so a
//  failure leaves no half-applied change; widget snapshots and Spotlight
//  update only after that commit.
//

import Foundation
import SwiftData

@MainActor
struct TemplateMutationBoundary {
    let context: ModelContext

    /// Commit an editor draft as a new template or onto the edited one.
    /// Callers check `draft.canSave` first.
    @discardableResult
    func save(_ draft: TemplateDraft, target: TemplateEditorTarget) throws -> WorkoutTemplate {
        let template: WorkoutTemplate
        switch target {
        case let .new(sortOrder):
            template = WorkoutTemplate(name: draft.trimmedName, sortOrder: sortOrder)
            context.insert(template)
        case let .edit(existing):
            template = existing
            template.name = draft.trimmedName
        }
        template.scheduledWeekdays = draft.scheduledWeekdays
        draft.replaceExercises(of: template, in: context)
        try commitEdit(of: template)
        return template
    }

    /// Write the fields of `updated` that differ from `saved` onto the
    /// template. A blank name is skipped, so clearing the field to retype it
    /// keeps the stored name. Returns false when nothing needed writing.
    @discardableResult
    func writeThrough(
        _ updated: TemplateDraft,
        from saved: TemplateDraft,
        to template: WorkoutTemplate
    ) throws -> Bool {
        let name = updated.trimmedName
        if !name.isEmpty, name != template.name {
            template.name = name
        }
        if updated.scheduledWeekdays != saved.scheduledWeekdays {
            template.scheduledWeekdays = updated.scheduledWeekdays
        }
        if updated.exercises != saved.exercises {
            updated.replaceExercises(of: template, in: context)
        }
        guard context.hasChanges else { return false }
        try commitEdit(of: template)
        return true
    }

    /// Commit changes already made to the template through a binding,
    /// such as the system rename field.
    func commitChanges(to template: WorkoutTemplate) throws {
        try commitEdit(of: template)
    }

    /// Append a configured exercise at the end of the template.
    func append(_ draft: ExerciseDraft, to template: WorkoutTemplate) throws {
        template.exercises.append(draft.makeTemplateExercise(sortOrder: template.exercises.count))
        try commitEdit(of: template)
    }

    /// Remove exercises, re-pack sort order so the next append lands at the
    /// right index, and dissolve a superset left with one member.
    func deleteExercises(_ exercises: [TemplateExercise], from template: WorkoutTemplate) throws {
        let doomedIDs = Set(exercises.map(\.id))
        for exercise in exercises {
            context.delete(exercise)
        }
        template.exercises.removeAll { doomedIDs.contains($0.id) }

        let remaining = template.orderedExercises
        let groups = SupersetGrouping.normalizing(remaining.map(\.supersetID))
        for (index, exercise) in remaining.enumerated() {
            exercise.sortOrder = index
            exercise.supersetID = groups[index]
        }
        try commitEdit(of: template)
    }

    /// Delete the template and renumber the rest in the same commit.
    func delete(_ template: WorkoutTemplate) throws {
        let id = template.id
        let remaining = try context.fetch(
            FetchDescriptor<WorkoutTemplate>(sortBy: [SortDescriptor(\.sortOrder)])
        ).filter { $0.id != id }
        context.delete(template)
        for (index, other) in remaining.enumerated() where other.sortOrder != index {
            other.sortOrder = index
        }
        try context.saveOrRollback()
        WidgetSnapshotWriter.writeAll(in: context)
        SpotlightIndexer.removeTemplate(id: id)
    }

    private func commitEdit(of template: WorkoutTemplate) throws {
        try context.saveOrRollback()
        WidgetSnapshotWriter.writeAll(in: context)
        SpotlightIndexer.index(template)
    }
}
