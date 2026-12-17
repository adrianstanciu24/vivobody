//
//  TemplateLoadControls.swift
//  vivobody
//
//  Shared template input for remembered versus deliberately fixed loads.
//  Missing initial loads require an explicit entry (any scrub), including intentional zero.
//

import SwiftUI
import VivoKit

struct TemplateLoadControls: View {
    @Binding var policy: TemplateLoadPolicy
    @Binding var weight: Double
    @Binding var hasStartingLoad: Bool
    let loadMode: ExerciseLoadMode
    let unit: WeightUnit
    let lastWeights: [Double]
    let lastDate: Date?
    var showsScrubHint: Bool = false
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: Space.md) {
            let layout = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: Space.xs))
                : AnyLayout(HStackLayout(spacing: Space.md))
            layout {
                Text(loadMode.inputLabel)
                    .panelLegend()
                    .frame(maxWidth: .infinity, alignment: .leading)
                policyMenu
            }

            if policy == .lastWorkout, !lastWeights.isEmpty {
                Text(previousLoads)
                    .font(.title2.weight(.semibold).monospacedDigit())
                    .foregroundStyle(Ink.primary)
                    .accessibilityLabel(TemplateLoadResolution(weights: lastWeights, source: "Last used", date: lastDate)
                        .summary(loadMode: loadMode, unit: unit))
                    .accessibilityIdentifier("templateLastUsedLoad")
            } else {
                if policy == .lastWorkout {
                    Text("First workout")
                        .font(.subheadline)
                        .foregroundStyle(Ink.secondary)
                        .accessibilityRepresentation {
                            Text("No previous \(loadMode.inputLabel.lowercased()) found")
                            Text("First workout \(loadMode.inputLabel.lowercased())")
                        }
                }
                // Any scrub counts as an explicit entry, so a missing load
                // is set without a separate confirmation step.
                BareScrubber(
                    value: Binding(
                        get: { WeightFormatter.toDisplay(weight, unit: unit) },
                        set: {
                            weight = WeightFormatter.toCanonical($0, unit: unit)
                            hasStartingLoad = true
                        }
                    ),
                    range: unit.strengthRange,
                    step: unit.strengthStep,
                    pointsPerStep: 8,
                    fontSize: 56,
                    unit: unit.symbol,
                    unitFontSize: 16,
                    numberColor: hasStartingLoad ? Ink.primary : Ink.tertiary,
                    unitColor: Ink.tertiary,
                    accessibilityLabel: loadMode.inputLabel,
                    showsScrubHint: showsScrubHint,
                    tickTone: .deep
                )

                if !hasStartingLoad {
                    Text(missingLoadNote)
                        .font(Typography.caption)
                        .foregroundStyle(Ink.secondary)
                }
            }
        }
    }

    private var policyMenu: some View {
        Menu {
            ForEach(TemplateLoadPolicy.allCases, id: \.self) { choice in
                Button {
                    policy = choice
                } label: {
                    if choice == policy {
                        Label(choice.title, systemImage: "checkmark")
                    } else {
                        Text(choice.title)
                    }
                }
            }
        } label: {
            HStack(spacing: Space.sm) {
                Text(policy.title)
                    .font(Typography.sectionHeading)
                Image(systemName: "chevron.up.chevron.down")
                    .font(Typography.caption)
            }
            .foregroundStyle(Ink.primary)
            .frame(minHeight: Space.tapMin)
            .contentShape(Rectangle())
        }
        .accessibilityLabel("\(loadMode.inputLabel) source")
        .accessibilityValue(policy.title)
        .accessibilityIdentifier("templateLoadPolicy")
    }

    private var previousLoads: String {
        let labels = lastWeights.map {
            loadMode.summaryLoadLabel($0, unit: unit) ?? WeightFormatter.string($0, unit: unit, includeUnit: true)
        }
        return Set(labels).count == 1 ? labels[0] : labels.joined(separator: " · ")
    }

    private var missingLoadNote: String {
        policy == .fixed
            ? "Scrub to set the \(loadMode.inputLabel.lowercased())"
            : "Scrub to set the first workout \(loadMode.inputLabel.lowercased())"
    }
}

#if DEBUG
    struct TemplateLoadControlsGallery: View {
        @State private var policy: TemplateLoadPolicy = .lastWorkout
        @State private var weight: Double = 135
        @State private var hasStartingLoad = false

        var body: some View {
            TemplateLoadControls(policy: $policy, weight: $weight, hasStartingLoad: $hasStartingLoad,
                                 loadMode: .external, unit: .lb, lastWeights: [155, 155, 150], lastDate: Date())
                .padding()
                .screenBackground()
        }
    }

    #Preview { TemplateLoadControlsGallery() }
#endif
