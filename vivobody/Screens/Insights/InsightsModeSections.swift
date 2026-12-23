//
//  InsightsModeSections.swift
//  vivobody
//
//  Focused section compositions for the Insights screen. Shape's compact
//  name/share previews link to recent exercise and rep distributions. Balance
//  keeps only the priority tug-of-war beams in the main scroll and moves the
//  qualified roster one level deeper.
//

import SwiftUI
import VivoKit

struct BalanceInsightsSection: View {
    let board: AntagonistBoard

    var body: some View {
        VStack(alignment: .leading, spacing: Space.lg) {
            SymmetrySection(board: board, presentation: .focus)

            if board.pairs.contains(where: {
                $0.hasMeaningfulWork && !SymmetryPresentation.focusIDs.contains($0.id)
            }) {
                NavigationLink {
                    InsightsDrilloutScreen(title: "All comparisons") {
                        SymmetrySection(board: board, presentation: .full)
                    }
                } label: {
                    InsightsDrilloutRow(
                        title: "All comparisons",
                        value: CountLabel.string(qualifiedCount, "pair"),
                        accessibilityIdentifier: "insightsBalanceAllLink"
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var qualifiedCount: Int {
        board.pairs.count(where: \.hasMeaningfulWork)
    }
}

// MARK: - Shape drill-outs

struct ExerciseMixLink: View {
    let board: ExerciseDominanceBoard
    let split: CompositionSplit

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        NavigationLink {
            InsightsReportScreen(
                title: "Exercise mix", scope: "Last 4 weeks",
                summary: "Strength composition", summaryID: "insightsExerciseMixInstrument"
            ) {
                ExerciseDominanceSection(board: board, split: split)
            }
        } label: {
            VStack(alignment: .leading, spacing: Space.lg) {
                SectionHeader(title: "Exercise mix", trailing: "last 4 weeks", showsDisclosure: true)
                exerciseCard
            }
            .contentShape(Rectangle())
            .multilineTextAlignment(.leading)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("insightsExerciseMixLink")
        .accessibilityLabel(exerciseAccessibilityLabel)
        .accessibilityHint("Opens the full recent exercise and exercise-type mix")
    }

    private var exerciseCard: some View {
        VStack(alignment: .leading, spacing: Space.sm) {
            if board.hasAny {
                ForEach(board.stats.prefix(3)) { stat in
                    let layout = dynamicTypeSize.isAccessibilitySize
                        ? AnyLayout(VStackLayout(alignment: .leading))
                        : AnyLayout(HStackLayout())
                    layout {
                        Text(stat.name)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Text("\(stat.sets) of \(board.totalSets) sets")
                            .font(.system(.caption, design: .monospaced))
                            .foregroundStyle(Ink.secondary)
                    }
                    .frame(minHeight: Space.tapMin)
                    Divider()
                }
            } else {
                Text("No recent strength sets").foregroundStyle(Ink.secondary)
            }
        }
    }

    private var exerciseAccessibilityLabel: String {
        guard let top = board.top else {
            return "Exercise mix, no strength sets in the last four weeks"
        }
        return "Exercise mix, last four weeks. Top exercise, \(top.name), \(percent(top.share)). Other exercises, \(percent(1 - top.share)). \(board.totalSets) working sets total."
    }
}

struct RepMixLink: View {
    let mix: IntensityMix
    let weeks: [IntensityWeek]
    let migration: RepRangeMigrationReport

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        NavigationLink {
            InsightsReportScreen(
                title: "Rep mix", scope: "Last 12 weeks",
                summary: CountLabel.string(mix.total, "set"), summaryID: "insightsRepMixInstrument"
            ) {
                IntensityMixSection(mix: mix, weeks: weeks, migration: migration)
            }
        } label: {
            VStack(alignment: .leading, spacing: Space.lg) {
                SectionHeader(title: "Rep mix", trailing: "last 12 weeks", showsDisclosure: true)
                repCard
            }
            .contentShape(Rectangle())
            .multilineTextAlignment(.leading)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("insightsRepMixLink")
        .accessibilityLabel(repAccessibilityLabel)
        .accessibilityHint("Opens the weekly rep-range history")
    }

    private var repCard: some View {
        VStack(alignment: .leading, spacing: Space.lg) {
            if let dominant = mix.dominant {
                GeometryReader { proxy in
                    HStack(spacing: 0) {
                        ForEach(IntensityZone.allCases, id: \.self) { zone in
                            Rectangle()
                                .fill(zone == dominant ? Tint.primary : zone == .endurance ? Ink.tertiary : Ink.studio)
                                .frame(width: proxy.size.width * mix.share(zone))
                        }
                    }
                }
                .frame(height: 10)
                StatStrip(stats: IntensityZone.allCases.map { zone in
                    Stat(value: signatureShareLabel(mix.share(zone)), label: "\(zone.repRange) reps")
                }, edgeAligned: true)
            } else {
                Text("No recent rep-tracked sets").foregroundStyle(Ink.secondary)
            }
        }
    }

    private var repAccessibilityLabel: String {
        guard let dominant = mix.dominant else {
            return "Rep mix, no rep-tracked sets in the last twelve weeks"
        }
        let leadingShare = mix.share(dominant)
        return "Rep mix, last twelve weeks. Top rep range, \(dominant.label), \(percent(leadingShare)). Other rep ranges, \(percent(1 - leadingShare)). Low reps, \(percent(mix.share(.strength))); moderate reps, \(percent(mix.share(.hypertrophy))); high reps, \(percent(mix.share(.endurance)))."
    }
}

private struct InsightsDrilloutRow: View {
    let title: String
    let value: String
    let accessibilityIdentifier: String
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Space.sm))
            : AnyLayout(HStackLayout(spacing: Space.lg))
        layout {
            Text(title)
                .font(Typography.title)
                .foregroundStyle(Ink.primary)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(value)
                .font(Typography.statValueCompact)
                .foregroundStyle(Tint.primaryText)
                .monospacedDigit()
            if !typeSize.isAccessibilitySize {
                Image(systemName: "chevron.right")
                    .font(Typography.sectionHeading)
                    .foregroundStyle(Ink.tertiary)
                    .accessibilityHidden(true)
            }
        }
        .frame(minHeight: Space.rowMin)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityIdentifier(accessibilityIdentifier)
        .accessibilityLabel("\(title), \(value)")
        .accessibilityHint("Opens the full comparison board")
    }
}

private func percent(_ share: Double) -> String {
    "\(Int((share * 100).rounded()))%"
}
