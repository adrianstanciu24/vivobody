//
//  StrengthRoutineBuilderSave.swift
//  vivobody
//
//  A generated week must not displace scheduled workouts without explicit consent.
//

import SwiftData
import SwiftUI

extension StrengthRoutineBuilderScreen {
    var scheduleMessage: String {
        let scheduled = existing.filter(\.isScheduled)
        guard !scheduled.isEmpty else { return "Save a separate, editable workout for each training day." }
        let occupied = Set(scheduled.flatMap(\.scheduledWeekdays))
        let overlap = occupied.intersection(weekdays.map(\.calendarValue))
        let warning = overlap.isEmpty ? "" : "Already scheduled: \(WeekdayLabels.summary(Array(overlap))). "
        return warning + "Replacing clears all existing training days, but keeps your workouts."
    }

    func savePlan(_ schedule: RoutineSchedule) {
        guard let plan, !plan.days.isEmpty, !plan.hasBlockingGaps else { return }
        do {
            let templates = try StrengthRoutineTemplateBatch.save(
                plan, drafts: drafts, catalogItems: catalogItems, availableEquipment: availableEquipment,
                schedule: schedule, existing: existing, in: modelContext
            )
            if let first = templates.first {
                onSaved?(first)
            }
            Haptics.soft()
            dismiss()
        } catch {
            saveError = SaveErrorBox(error, situation: .template)
        }
    }
}
