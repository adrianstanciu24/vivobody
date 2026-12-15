//
//  MuscleMapDetailsSheet.swift
//  vivobody
//
//  The spectrum and muscle markers reflect long-term training. Recent volume,
//  confidence and exercise sources are independent readings.
//

import SwiftUI
import VivoKit

struct MuscleMapDetailsSheet: View {
    let report: MuscleMapReport
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .title2) private var digitHeight: CGFloat = 22

    private struct BandGroup: Identifiable {
        let band: MuscleDevelopmentBand
        let entries: [MuscleMapEntry]

        var id: MuscleDevelopmentBand {
            band
        }
    }

    private var sections: [BandGroup] {
        let sorted = report.entries.sorted {
            if $0.channels.intensity == $1.channels.intensity {
                return $0.muscle.displayName < $1.muscle.displayName
            }
            return $0.channels.intensity > $1.channels.intensity
        }
        let grouped = Dictionary(grouping: sorted, by: \.band)
        return MuscleDevelopmentBand.allCases.compactMap { band in
            grouped[band].map { BandGroup(band: band, entries: $0) }
        }
    }

    var body: some View {
        let groups = sections
        NavigationStack {
            ScrollView(.vertical) {
                LazyVStack(alignment: .leading, spacing: 0, pinnedViews: typeSize.isAccessibilitySize ? [] : [.sectionHeaders]) {
                    DevelopmentScale(usesAccessibilityLayout: typeSize.isAccessibilitySize)
                        .padding(.bottom, Space.lg)
                    if groups.isEmpty {
                        ProgressView()
                            .frame(maxWidth: .infinity)
                    } else if groups.last?.band == .noData {
                        Text("Log working sets to see how your training is distributed across muscles.")
                            .foregroundStyle(Ink.secondary)
                            .padding(.bottom, Space.md)
                    } else {
                        distribution(groups)
                            .padding(.bottom, Space.md)
                    }
                    ForEach(groups.reversed()) { group in
                        bandSection(group)
                    }
                }
                .padding(.horizontal, Space.gutter)
                .padding(.top, Space.lg)
                .padding(.bottom, Space.section)
                .frame(maxWidth: .infinity, alignment: .leading)
                // Keep long exercise names inside the vertical scroll viewport.
                .containerRelativeFrame(.horizontal)
            }
            .scrollBounceBehavior(.basedOnSize, axes: .vertical)
            .background(Surface.instrument.ignoresSafeArea())
            .navigationTitle("Training development")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .presentationDetents(typeSize.isAccessibilitySize ? [.large] : [.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private func distribution(_ groups: [BandGroup]) -> some View {
        let parts = groups.map { "\($0.entries.count) \($0.band.displayName.lowercased())" }
        let channels = groups.flatMap { $0.entries.reversed().map(\.channels) }
        return VStack(spacing: Space.md) {
            HStack(spacing: Space.md) {
                Text("\(report.entries.count) muscles")
                    .instrumentCaption()
                    .layoutPriority(1)
                if typeSize.isAccessibilitySize {
                    Spacer(minLength: 0)
                } else {
                    DevelopmentRibbon(source: .distribution(channels))
                }
            }
            if typeSize.isAccessibilitySize {
                ForEach(groups) { group in
                    HStack {
                        marker(for: group.band)
                        Text(group.band.displayName)
                        Spacer()
                        Text(group.entries.count, format: .number)
                            .monospacedDigit()
                    }
                }
            } else {
                HStack(alignment: .top, spacing: Space.xs) {
                    ForEach(groups) { group in
                        VStack(spacing: Space.sm) {
                            InstrumentReadout(value: "\(group.entries.count)", role: .count,
                                              height: digitHeight, limit: 60)
                                .fixedSize()
                            HStack(spacing: Space.xs) {
                                marker(for: group.band)
                                Text(group.band.displayName)
                                    .font(.caption)
                                    .foregroundStyle(Ink.secondary)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.75)
                            }
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
            }
        }
        .foregroundStyle(Ink.primary)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Development across \(report.entries.count) muscles: " + parts.joined(separator: ", "))
    }

    private func marker(for band: MuscleDevelopmentBand) -> some View {
        let channels = band == .noData ? MuscleMapChannels.noData : MuscleMapChannels(intensity: band.representativeIntensity)
        return Circle()
            .fill(channels.developmentColor(in: scheme))
            .frame(width: 6, height: 6)
    }

    private func bandSection(_ group: BandGroup) -> some View {
        let count = group.entries.count == 1 ? "1 muscle" : "\(group.entries.count) muscles"
        return Section {
            if group.band == .noData, group.entries.count != report.entries.count {
                Text("No working-set history")
                    .font(.subheadline)
                    .foregroundStyle(Ink.secondary)
                    .padding(.top, Space.sm)
            }

            ForEach(group.entries) { entry in
                if entry.id != group.entries.first?.id {
                    Divider()
                }
                row(entry)
            }
        } header: {
            JournalHeading(
                title: group.band.displayName,
                trailing: group.band == .noData || typeSize.isAccessibilitySize ? count : "Effective sets · 14 days"
            )
            .padding(.top, Space.md)
            .padding(.bottom, Space.sm)
            .background(Surface.instrument)
        }
    }

    private func row(_ entry: MuscleMapEntry) -> some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Space.xs))
            : AnyLayout(HStackLayout(alignment: .center, spacing: Space.md))
        return VStack(alignment: .leading, spacing: Space.sm) {
            layout {
                HStack(spacing: Space.sm) {
                    swatch(entry)
                    Text(entry.muscle.displayName)
                        .font(.system(.title3, weight: .regular))
                        .fixedSize(horizontal: false, vertical: true)
                }
                if !typeSize.isAccessibilitySize {
                    Spacer(minLength: 0)
                }
                if entry.band != .noData {
                    if typeSize.isAccessibilitySize {
                        Text("\(format(entry.effectiveSets14d)) effective sets in 14 days")
                            .font(.body)
                    } else {
                        InstrumentReadout(value: format(entry.effectiveSets14d), role: .count,
                                          height: digitHeight, limit: 96)
                            .fixedSize()
                    }
                }
            }
            .foregroundStyle(Ink.primary)
            if entry.band != .noData {
                Text(detail(entry))
                    .font(.footnote)
                    .foregroundStyle(Ink.secondary)
            } else if !entry.muscle.isVisualized {
                Text("Not shown on the body model")
                    .font(.footnote)
                    .foregroundStyle(Ink.secondary)
            }
            if !entry.topExercises.isEmpty {
                Text(entry.topExercises.joined(separator: " · "))
                    .font(.footnote)
                    .foregroundStyle(Ink.tertiary)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.vertical, Space.lg)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabel(entry))
    }

    @ViewBuilder
    private func swatch(_ entry: MuscleMapEntry) -> some View {
        if entry.muscle.isVisualized {
            Circle()
                .fill(entry.channels.developmentColor(in: scheme))
                .frame(width: 9, height: 9)
        } else {
            Circle()
                .strokeBorder(Ink.secondary, lineWidth: 1)
                .frame(width: 9, height: 9)
        }
    }

    private func detail(_ entry: MuscleMapEntry) -> String {
        var parts: [String] = []
        if entry.band == .noData {
            parts.append("No working-set history")
        } else {
            parts.append(entry.daysSinceLastTrained.map(lastTrainedLabel) ?? "Last training unknown")
            parts.append(confidenceLabel(entry))
        }
        if !entry.muscle.isVisualized {
            parts.append("Not shown on the body model")
        }
        return parts.joined(separator: " · ")
    }

    private func lastTrainedLabel(_ days: Int) -> String {
        switch days {
        case ..<1: "Trained today"
        case 1: "Trained yesterday"
        default: "Trained \(days) days ago"
        }
    }

    private func confidenceLabel(_ entry: MuscleMapEntry) -> String {
        switch entry.confidence {
        case .limited, nil: "Limited data"
        case .moderate: "Moderate confidence"
        case .high: "High confidence"
        }
    }

    private func accessibilityLabel(_ entry: MuscleMapEntry) -> String {
        var parts = ["\(entry.muscle.displayName), \(entry.band.displayName)"]
        if entry.band != .noData {
            parts.append("\(format(entry.effectiveSets14d)) effective sets in 14 days")
        }
        parts.append(detail(entry))
        if !entry.topExercises.isEmpty {
            parts.append(entry.topExercises.joined(separator: ", "))
        }
        return parts.joined(separator: ". ")
    }

    private func format(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(1)))
    }
}
