//
//  StrengthRoutineBuilderInteractions.swift
//  vivobody
//
//  Screen-state translation for the strength routine builder. This file joins
//  authored catalog/history signals to the pure planner and keeps selection,
//  lock, swap, and regeneration behavior out of the SwiftUI layout.
//

import SwiftUI
import VivoKit

extension StrengthRoutineBuilderScreen {
    func toggleWeekday(_ weekday: StrengthRoutineWeekday) {
        if weekdays.contains(weekday) {
            weekdays.remove(weekday)
        } else {
            weekdays.insert(weekday)
        }
    }

    func toggleEquipment(_ equipment: Equipment) {
        if availableEquipment.contains(equipment) {
            availableEquipment.remove(equipment)
        } else {
            availableEquipment.insert(equipment)
        }
    }

    func equipmentIdentifier(_ equipment: Equipment) -> String {
        let suffix = equipment.displayName.replacingOccurrences(of: " ", with: "")
        return "strengthRoutineEquipment\(suffix)"
    }

    func buildRoutine() {
        guard (2 ... 4).contains(weekdays.count) else {
            return
        }
        let nextPlan = StrengthRoutineBuilder.build(
            input: builderInput,
            candidates: candidates
        )
        selectedDayValue = nextPlan.days.first?.weekday.rawValue
            ?? weekdayChoices.first(where: weekdays.contains)?.rawValue
            ?? StrengthRoutineWeekday.monday.rawValue
        show(nextPlan)
        Haptics.soft()
    }

    func show(_ updated: StrengthRoutinePlan) {
        drafts = StrengthRoutineTemplateBatch.drafts(for: updated, catalogItems: catalogItems, keeping: drafts)
        plan = updated
        showsGapDetails = updated.hasBlockingGaps
    }

    func regenerateUnlocked() {
        guard let currentPlan = plan else { return }
        let slotIDs = currentPlan.days.flatMap(\.slots).compactMap { slot -> StrengthRoutineSlotID? in
            guard let id = slot.exercise?.catalogID, lockedSelections[slot.id] == nil,
                  !includedCatalogIDs.contains(id) else { return nil }
            return slot.id
        }
        show(StrengthRoutineBuilder.replacing(
            slotIDs: slotIDs,
            in: currentPlan,
            input: builderInput,
            candidates: candidates
        ))
        editedDraft = true
        Haptics.soft()
    }

    func toggleLock(_ slot: StrengthRoutineSlot) {
        if lockedSelections[slot.id] != nil {
            lockedSelections.removeValue(forKey: slot.id)
        } else {
            lockedSelections[slot.id] = slot.exercise?.catalogID
        }
        Haptics.selection()
    }

    func swap(_ slotID: StrengthRoutineSlotID, with catalogID: String) {
        guard let plan else { return }
        var selections = [StrengthRoutineSlotID: String]()
        for slot in plan.days.flatMap(\.slots) {
            selections[slot.id] = slot.exercise?.catalogID
        }
        selections[slotID] = catalogID
        editedDraft = true
        lockedSelections[slotID] = catalogID
        show(StrengthRoutineBuilder.build(input: builderInput.replacingLocks(with: selections), candidates: candidates))
    }

    func pickerPurpose(
        for target: StrengthRoutinePickerTarget
    ) -> ExercisePickerPurpose {
        let excluded = pickerExcludedItemIDs(for: target)
        switch target {
        case .include:
            return .routineInclude(
                excludedIDs: excluded,
                equipment: availableEquipment
            )
        case .avoid:
            return .routineAvoid(
                excludedIDs: excluded,
                equipment: availableEquipment
            )
        case let .swap(slotID):
            let compatibleCatalogIDs = Set(candidates.compactMap { candidate in
                StrengthRoutineBuilder.isCompatible(
                    candidate: candidate,
                    with: slotID.kind,
                    goal: goal
                ) ? candidate.catalogID : nil
            })
            return .routineSwap(
                excludedIDs: excluded,
                equipment: availableEquipment,
                compatibleCatalogIDs: compatibleCatalogIDs
            )
        }
    }

    func applyPickedExercise(
        _ item: ExerciseCatalogItem,
        to target: StrengthRoutinePickerTarget
    ) {
        guard let catalogID = item.catalogID else { return }
        switch target {
        case .include:
            excludedCatalogIDs.remove(catalogID)
            includedCatalogIDs.insert(catalogID)
        case .avoid:
            includedCatalogIDs.remove(catalogID)
            excludedCatalogIDs.insert(catalogID)
        case let .swap(slotID):
            guard
                let candidate = candidates.first(where: { $0.catalogID == catalogID }),
                StrengthRoutineBuilder.isCompatible(
                    candidate: candidate,
                    with: slotID.kind,
                    goal: goal
                )
            else {
                Haptics.caution()
                return
            }
            swap(slotID, with: catalogID)
        }
    }

    func preferenceItems(
        matching catalogIDs: Set<String>
    ) -> [ExerciseCatalogItem] {
        catalogItems
            .filter { item in
                guard let catalogID = item.catalogID else { return false }
                return catalogIDs.contains(catalogID)
            }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    func dayChoices(for plan: StrengthRoutinePlan) -> [StrengthRoutineDayChoice] {
        plan.days.map { day in
            StrengthRoutineDayChoice(
                id: day.weekday.rawValue,
                shortLabel: day.weekday.shortName,
                fullLabel: day.weekday.fullName,
                detail: "\(day.slots.compactMap(\.exercise).count) ex"
            )
        }
    }

    func selectedDay(in plan: StrengthRoutinePlan) -> StrengthRoutineDay? {
        plan.days.first { $0.weekday.rawValue == selectedDayValue }
            ?? plan.days.first
    }

    func displayedGapMessages(in plan: StrengthRoutinePlan) -> [String] {
        let relevant = plan.hasBlockingGaps
            ? plan.gaps.filter { $0.severity == .blocking }
            : plan.gaps
        var seen: Set<String> = []
        return relevant.map(\.message).filter { seen.insert($0).inserted }
    }

    func exerciseDisplay(
        _ exercise: StrengthRoutineExercise,
        in slot: StrengthRoutineSlot,
        day: StrengthRoutineDay,
        position: Int,
        count: Int
    ) -> StrengthRoutineExerciseDisplay {
        let isIncluded = includedCatalogIDs.contains(exercise.catalogID)
        let draft = drafts[slot.id]
        let history = draft.flatMap { sessionAnalytics?.exerciseHistorySummaries[$0.historyKey] }
        return StrengthRoutineExerciseDisplay(
            id: slotIdentifier(slot.id),
            day: "\(day.weekday.fullName), \(day.title)",
            position: position,
            count: count,
            name: exercise.name,
            prescription: draft?.loadSummary(history: history, unit: WeightUnit(rawValue: unitRaw) ?? .lb) ?? prescriptionText(exercise.prescription),
            reason: isIncluded
                ? "Included by you"
                : exercise.selectionReasons.first(where: { $0 != .lockedByUser })?.summary ?? slot.kind.title,
            isIncluded: isIncluded,
            isLocked: lockedSelections[slot.id] != nil
        )
    }

    func loadFamiliarity() {
        guard let summaries = sessionAnalytics?.resolvedExerciseHistory(
            in: modelContext
        ) else { return }

        familiarityByCatalogID = Dictionary(catalogItems.compactMap { item -> (String, StrengthRoutineFamiliarity)? in
            guard
                let catalogID = item.catalogID,
                let summary = summaries[item.historyKey]
            else { return nil }
            return (
                catalogID,
                StrengthRoutineFamiliarity(
                    sessionCount: summary.sessionCount,
                    lastPerformedAt: summary.latestPerformanceDate
                )
            )
        }, uniquingKeysWith: { first, _ in first })
    }

    private func pickerExcludedItemIDs(
        for target: StrengthRoutinePickerTarget
    ) -> Set<UUID> {
        let catalogIDs: Set<String> = switch target {
        case .include, .avoid:
            includedCatalogIDs.union(excludedCatalogIDs)
        case .swap:
            Set(plan?.exercises.map(\.catalogID) ?? []).union(excludedCatalogIDs)
        }
        return Set(catalogItems.compactMap { item in
            guard let catalogID = item.catalogID, catalogIDs.contains(catalogID) else {
                return nil
            }
            return item.id
        })
    }

    private func prescriptionText(
        _ prescription: StrengthRoutinePrescription
    ) -> String {
        if let reps = prescription.targetReps {
            return "\(prescription.sets) × \(reps) reps"
        }
        if let seconds = prescription.targetDurationSeconds {
            return "\(prescription.sets) × \(seconds) sec"
        }
        return CountLabel.string(prescription.sets, "set")
    }

    private func slotIdentifier(_ slotID: StrengthRoutineSlotID) -> String {
        let kind = slotID.kind.title.replacingOccurrences(of: " ", with: "")
        return "\(slotID.weekday.rawValue)-\(kind)-\(slotID.occurrence)"
    }
}
