import SwiftUI
import VivoKit

struct ExerciseDetailPerformanceSection: View {
    let readModel: ExerciseDetailReadModel
    let unit: WeightUnit
    let compact: Bool

    var body: some View {
        if readModel.hasHistory {
            VStack(alignment: .leading, spacing: Space.sm) {
                if !compact {
                    Text("YOUR PERFORMANCE")
                        .font(Typography.metricUnit)
                        .tracking(1.4)
                        .foregroundStyle(Ink.secondary)
                }
                if let latest = readModel.recentSessions.first {
                    metric("Last workout", value: latest.metric.display)
                        .accessibilityLabel("Last workout, \(latest.accessibilityLabel)")
                }
                if !compact {
                    let best = readModel.bestSet
                    if best.date != nil, best.value != "—" {
                        let value = [best.value, best.unit, best.detail].compactMap(\.self).joined(separator: " ")
                        metric(readModel.exercise.supportsPerformanceRecord ? "Personal best" : "Best set", value: value)
                            .accessibilityLabel(best.accessibilityLabel)
                    }
                    NavigationLink {
                        ExerciseProgressScreen(readModel: readModel, unit: unit)
                    } label: {
                        HStack {
                            Text("View progress").font(Typography.headline)
                            Spacer()
                            Image(systemName: "arrow.up.right").accessibilityHidden(true)
                        }
                        .foregroundStyle(Tint.primaryText)
                        .frame(minHeight: Space.tapMin)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("exercise-view-progress")
                }
            }
        }
    }

    private func metric(_ title: String, value: String) -> some View {
        LabeledContent {
            Text(value)
                .font(Typography.metricInline)
                .monospacedDigit()
                .foregroundStyle(Ink.primary)
        } label: {
            Text(title).font(Typography.headline).foregroundStyle(Ink.secondary)
        }
        .accessibilityElement(children: .ignore)
    }
}

private struct ExerciseProgressScreen: View {
    let readModel: ExerciseDetailReadModel
    let unit: WeightUnit
    @State private var range: ExerciseDetailChartRange = .all
    @State private var chartMetric: ExerciseDetailChartMetric = .weight

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.xl) {
                Text(readModel.exercise.name)
                    .font(Typography.display)
                    .foregroundStyle(Ink.primary)
                    .accessibilityAddTraits(.isHeader)
                ExerciseBestHeroCard(bestSet: readModel.bestSet, frequency: readModel.frequency)
                if let load = readModel.effectiveLoad {
                    KitRow(title: "Effective load", subtitle: load.explanationText) {
                        Text(load.valueText)
                            .font(Typography.statValue)
                            .foregroundStyle(Ink.primary)
                            .monospacedDigit()
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(load.accessibilityLabel)
                }
                ExerciseDetailProgressSection(
                    readModel: readModel, unit: unit,
                    selectedMetric: $chartMetric, selectedRange: $range
                )
                ExerciseDetailWeeklyVolumeSection(volume: readModel.weeklyVolume)
                ExerciseDetailRhythmSection(cadence: readModel.cadence, now: readModel.now)
                ExerciseDetailEffortSection(effort: readModel.effort)
                ExerciseStaminaSection(report: readModel.stamina)
                ExerciseDetailRecentSessionsSection(rows: readModel.recentSessions)
            }
            .padding(.bottom, Space.xxl)
            .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
        }
        .contentMargins(.horizontal, Space.gutter, for: .scrollContent)
        .navigationTitle("Progress")
        .navigationBarTitleDisplayMode(.inline)
        .screenBackground()
    }
}
