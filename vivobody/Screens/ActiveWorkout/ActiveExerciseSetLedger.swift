//
//  ActiveExerciseSetLedger.swift
//  vivobody
//
//  The page of an exercise with no set left to do: a status line and one
//  full-width button per logged set, ending in an Add set row. It consumes
//  immutable values and emits UUID actions; ActiveExerciseCard owns the edit
//  sheet and every mutation.
//

import SwiftUI
import VivoKit

struct ActiveSetLedgerActions {
    let edit: (UUID) -> Void
    let markNotDone: (UUID) -> Void
    let delete: (UUID) -> Void
    let addSet: () -> Void
}

struct ActiveSetLedgerSummary: View {
    let input: ActiveSetLedgerInput

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Space.sm) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(Tint.primaryText)
                .accessibilityHidden(true)
            Text("Complete · \(input.summary)")
                .monospacedDigit()
                .foregroundStyle(Ink.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(Typography.sectionLabel)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("setLedgerSummary")
    }
}

struct ActiveSetLedgerList: View {
    let input: ActiveSetLedgerInput
    let actions: ActiveSetLedgerActions
    /// False where an enclosing scroll view already moves the whole page.
    let scrolls: Bool

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private static let rowMinHeight: CGFloat = 56
    private static let numberColumnWidth: CGFloat = 20

    var body: some View {
        if scrolls {
            ScrollView(.vertical, showsIndicators: false) {
                rows
            }
            .scrollBounceBehavior(.basedOnSize)
        } else {
            rows
        }
    }

    private var rows: some View {
        VStack(spacing: Space.sm) {
            ForEach(input.rows) { row in
                setRow(row)
            }
            addSetRow
        }
    }

    private func setRow(_ row: ActiveSetLedgerRowInput) -> some View {
        Button {
            actions.edit(row.id)
        } label: {
            HStack(spacing: Space.md) {
                Text("\(row.number)")
                    .font(Typography.metricUnit)
                    .monospacedDigit()
                    .foregroundStyle(Ink.tertiary)
                    .frame(minWidth: Self.numberColumnWidth, alignment: .leading)
                rowValues(row)
                Image(systemName: "chevron.right")
                    .font(Typography.caption.weight(.semibold))
                    .foregroundStyle(Ink.tertiary)
            }
            .padding(.horizontal, Space.lg)
            .padding(.vertical, Space.sm)
            .frame(maxWidth: .infinity, minHeight: Self.rowMinHeight, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .coloredGlassControl(cornerRadius: Radius.chip)
        .contextMenu {
            Button {
                actions.edit(row.id)
            } label: {
                Label("Edit set", systemImage: "pencil")
            }
            Button {
                actions.markNotDone(row.id)
            } label: {
                Label("Mark not done", systemImage: "arrow.uturn.backward")
            }
            Button(role: .destructive) {
                actions.delete(row.id)
            } label: {
                Label("Delete set", systemImage: "trash")
            }
        }
        .accessibilityLabel("Set \(row.number)")
        .accessibilityValue(row.accessibilityValue)
        .accessibilityHint("Opens this set for editing")
        .accessibilityAction(named: "Mark not done") { actions.markNotDone(row.id) }
        .accessibilityAction(named: "Delete set") { actions.delete(row.id) }
    }

    /// Work leads and its qualifier trails; enlarged text stacks them so
    /// neither is squeezed.
    @ViewBuilder
    private func rowValues(_ row: ActiveSetLedgerRowInput) -> some View {
        let value = Text(row.value)
            .font(Typography.statValueCompact)
            .monospacedDigit()
            .foregroundStyle(Ink.primary)
        let detail = row.detail.map {
            Text($0)
                .font(Typography.metricUnit)
                .monospacedDigit()
                .foregroundStyle(Ink.secondary)
        }
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: Space.xs) {
                value
                detail
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            HStack(alignment: .firstTextBaseline, spacing: Space.sm) {
                value
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Spacer(minLength: 0)
                detail
                    .lineLimit(1)
            }
        }
    }

    private var addSetRow: some View {
        Button(action: actions.addSet) {
            HStack(spacing: Space.md) {
                Image(systemName: "plus")
                    .font(Typography.sectionLabel)
                    .frame(minWidth: Self.numberColumnWidth, alignment: .leading)
                    .accessibilityHidden(true)
                Text("Add set")
                    .font(Typography.headline)
                Spacer(minLength: 0)
            }
            .foregroundStyle(Ink.secondary)
            .padding(.horizontal, Space.lg)
            .padding(.vertical, Space.sm)
            .frame(maxWidth: .infinity, minHeight: Self.rowMinHeight, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .contentChip()
        .accessibilityHint("Adds another set to this exercise")
        .accessibilityIdentifier("ledgerAddSetButton")
    }
}
