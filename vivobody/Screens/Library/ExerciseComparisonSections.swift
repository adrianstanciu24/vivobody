//  ExerciseComparisonSections.swift
//  vivobody

import SwiftUI
import VivoKit

extension ExerciseComparisonScreen {
    var movementPanel: some View {
        VStack(alignment: .leading, spacing: Space.lg) {
            Text("Movement").panelLegend()
                .accessibilityIdentifier("comparison-movement")
            HStack(alignment: .top, spacing: Space.lg) {
                movementReading(anchor, side: "A", tint: .accent)
                movementReading(other, side: "B", tint: .compare)
            }
            factBoard(comparison.movementRows.filter { !["Pattern", "Mechanic"].contains($0.label) })
            if let note = comparison.directionNote {
                explanation("Why this direction?", note, expanded: $showsDirectionExplanation)
                    .accessibilityIdentifier("comparison-direction-explanation")
            }
            instructionsSection
        }
    }

    private func movementReading(_ item: ExerciseCatalogItem, side: String, tint: MuscleMapTint) -> some View {
        let title = item.movementLabel ?? item.trainingRole?.displayName ?? (item.mechanic == .isolation ? "Isolation" : "Not set")
        return VStack(alignment: .leading, spacing: Space.xs) {
            reading(title, tint: tint)
            if title != item.mechanic.displayName {
                Text(item.mechanic.displayName)
                    .font(Typography.headline)
                    .foregroundStyle(Ink.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Exercise \(side), \(item.name). \(title), \(item.mechanic.displayName).")
    }

    var trackingPanel: some View {
        let rows = comparison.trackingRows
        return VStack(alignment: .leading, spacing: Space.lg) {
            Text("Personal records").panelLegend()
                .accessibilityIdentifier("comparison-tracking")
            if let records = rows.first(where: { $0.label == "Records" }) {
                HStack(alignment: .top, spacing: Space.lg) {
                    reading(records.anchorValue, tint: .accent)
                        .accessibilityLabel("Records. \(anchor.name): \(records.anchorValue).")
                    reading(records.otherValue, tint: .compare)
                        .accessibilityLabel("Records. \(other.name): \(records.otherValue).")
                }
            }
            factBoard(rows.filter { $0.label != "Records" })
            if let note = comparison.progressionNote {
                explanation("How tracking differs", note, expanded: $showsTrackingExplanation)
                    .accessibilityIdentifier("comparison-tracking-explanation")
            }
        }
    }

    private func reading(_ title: String, tint: MuscleMapTint) -> some View {
        Text(title)
            .font(.system(.title, weight: .bold))
            .tracking(-0.9)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .foregroundStyle(comparisonLabelColor(tint))
    }

    private func explanation(_ title: String, _ note: String, expanded: Binding<Bool>) -> some View {
        DisclosureGroup(isExpanded: expanded) {
            Text(note)
                .font(Typography.body)
                .foregroundStyle(Ink.secondary)
                .fixedSize(horizontal: false, vertical: true)
        } label: {
            Label(title, systemImage: "info.circle")
                .font(Typography.sectionHeading)
                .foregroundStyle(Ink.secondary)
                .frame(maxWidth: .infinity, minHeight: Space.tapMin, alignment: .leading)
        }
        .tint(Ink.tertiary)
    }

    private func factBoard(_ rows: [ExerciseComparison.FactRow]) -> some View {
        VStack(spacing: 0) {
            ForEach(rows.filter(\.differs) + rows.filter { !$0.differs }, id: \.label) { row in
                SectionDivider()
                VStack(alignment: .leading, spacing: Space.sm) {
                    Text(row.differs ? row.label : "\(row.label) / Both").panelLegend()
                    if row.differs {
                        HStack(alignment: .top, spacing: Space.lg) {
                            Text(row.anchorValue)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .foregroundStyle(comparisonLabelColor(.accent))
                            Text(row.otherValue)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .foregroundStyle(comparisonLabelColor(.compare))
                        }
                    } else {
                        Text(row.anchorValue).foregroundStyle(Ink.studio)
                    }
                }
                .font(Typography.headline)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, Space.md)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(factAccessibilityLabel(row))
            }
            SectionDivider()
        }
    }

    private func factAccessibilityLabel(_ row: ExerciseComparison.FactRow) -> String {
        if row.differs {
            return "\(row.label). \(anchor.name): \(row.anchorValue). "
                + "\(other.name): \(row.otherValue)."
        }
        return "\(row.label). \(anchor.name) and \(other.name): \(row.anchorValue)."
    }

    // MARK: - Technique drill-outs

    @ViewBuilder
    private var instructionsSection: some View {
        let anchorHasSteps = anchor.execution != nil
        let otherHasSteps = other.execution != nil
        if anchorHasSteps || otherHasSteps {
            VStack(alignment: .leading, spacing: Space.md) {
                Text("How to perform").panelLegend()

                VStack(spacing: Space.sm) {
                    if anchorHasSteps {
                        instructionsLink(for: anchor, side: "A", tint: .accent)
                    }
                    if otherHasSteps {
                        instructionsLink(for: other, side: "B", tint: .compare)
                    }
                }
            }
        }
    }

    private func instructionsLink(
        for item: ExerciseCatalogItem,
        side: String,
        tint: MuscleMapTint
    ) -> some View {
        NavigationLink {
            ExerciseInstructionsScreen(item: item)
        } label: {
            HStack(spacing: Space.md) {
                Text(side)
                    .font(Typography.statValueCompact)
                    .foregroundStyle(comparisonLabelColor(tint))
                    .frame(width: 34)

                Text(item.name)
                    .font(Typography.headline)
                    .foregroundStyle(Ink.primary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Image(systemName: "chevron.right")
                    .font(Typography.sectionHeading)
                    .foregroundStyle(Ink.tertiary)
                    .accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity, minHeight: 54, alignment: .leading)
            .overlay(alignment: .bottom) { SectionDivider() }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("How to perform \(item.name)")
        .accessibilityHint("Opens exercise instructions")
        .accessibilityIdentifier("comparison-how-to-\(side.lowercased())")
    }
}
