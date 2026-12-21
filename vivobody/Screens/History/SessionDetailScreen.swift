//  SessionDetailScreen.swift
//  An archived receipt can show its own measurements before the comparison baseline arrives.

import SwiftUI
import VivoKit

struct SessionDetailScreen: View {
    let session: WorkoutSession
    /// Asks the presenter to confirm and delete this workout. Without
    /// it the screen offers no delete.
    var onDelete: (() -> Void)? = nil
    /// Opens this workout in the workout screen. Without it the screen
    /// offers no edit.
    var onEdit: (() -> Void)? = nil
    var timingController: WorkoutSessionController?
    var onTimingSaved: ((WorkoutSession) -> Void)?
    @State private var showsTiming = false
    /// False while another workout is in progress, which keeps the edit
    /// action visible but unavailable.
    var canEdit: Bool = true

    @Environment(\.sessionAnalytics) private var sessionAnalytics

    @AppStorage(SettingsKey.weightUnit)
    private var unitRaw: String = SettingsDefaults.weightUnit

    private var unit: WeightUnit {
        WeightUnit(rawValue: unitRaw) ?? .lb
    }

    @State private var collapsed = false

    var body: some View {
        let presentation = SessionDetailPresentation(session: session, unit: unit)
        let prExerciseIDs = sessionAnalytics?.prExerciseIDs(for: session.id) ?? []
        GeometryReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: Space.xl) {
                    header(presentation)
                        .padding(.top, proxy.safeAreaInsets.top + Space.md)
                        .background(HistoryPrintBackground())
                    VStack(alignment: .leading, spacing: Space.xl) {
                        if sessionAnalytics?.hasCoreReports == false {
                            ReceiptReadout(metric: presentation.receiptMetric)
                            InstrumentLoading(label: "Comparing workouts")
                        } else if let comparison = loadComparison(for: presentation) {
                            WorkoutLoadComparisonChart(
                                comparison: comparison, unit: unit, receipt: presentation.receiptMetric
                            )
                        } else {
                            ReceiptReadout(metric: presentation.receiptMetric)
                        }
                        HStack {
                            Text("TOP SET").font(.subheadline.monospaced()).foregroundStyle(Ink.secondary)
                            Spacer()
                            Text(presentation.topSetValue).font(Typography.metricInline)
                        }
                        .padding(.vertical, Space.md)
                        .overlay(alignment: .top) { Divider() }
                        .overlay(alignment: .bottom) { Divider() }
                        .accessibilityElement(children: .combine)

                        VStack(alignment: .leading, spacing: Space.md) {
                            Text("Exercises")
                                .font(.largeTitle.bold()).tracking(-1.5)
                                .accessibilityAddTraits(.isHeader)
                            ForEach(Array(presentation.exerciseRows.enumerated()), id: \.element.exercise.id) { index, row in
                                ExerciseDetailRow(
                                    presentation: row, unit: unit,
                                    isPR: prExerciseIDs.contains(row.exercise.id),
                                    number: index + 1,
                                    showsContribution: presentation.exerciseRows.count > 1
                                )
                            }
                        }
                    }
                    .padding(.horizontal, Space.gutter)
                    .padding(.bottom, Space.xxl)
                }
            }
            .onScrollGeometryChange(for: Bool.self) { geometry in
                geometry.contentOffset.y + geometry.contentInsets.top > 84
            } action: { _, value in
                collapsed = value
            }
            .scrollEdgeEffectHidden(!collapsed, for: .top)
            .ignoresSafeArea(edges: .top)
        }
        .screenBackground()
        .navigationTitle(collapsed ? presentation.workoutTitle : "Workout")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(collapsed ? .visible : .hidden, for: .navigationBar)
        .toolbarColorScheme(collapsed ? .dark : .light, for: .navigationBar)
        .toolbar {
            if onEdit != nil || onDelete != nil {
                ToolbarItem(placement: .topBarTrailing) {
                    optionsMenu.tint(collapsed ? Tint.primaryText : .black)
                }
            }
        }
    }

    private func header(_ presentation: SessionDetailPresentation) -> some View {
        VStack(alignment: .leading, spacing: Space.md) {
            Text(presentation.workoutTitle.uppercased())
                .font(.system(size: 68, weight: .bold))
                .tracking(-2.5)
                .lineLimit(2)
                .minimumScaleFactor(0.53)
                .accessibilityLabel(presentation.workoutTitle)
                .accessibilityAddTraits(.isHeader)
            HStack {
                Text(WorkoutDateLine.day(session.date).uppercased())
                Spacer()
                Text(WorkoutDateLine.time(session.date))
            }
            .font(.subheadline.monospaced())
            Rectangle().frame(height: 1)
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: Space.sm) {
                    firstStats(presentation)
                    Spacer(minLength: 0)
                    lastStats(presentation)
                }
                VStack(spacing: Space.md) {
                    HStack { firstStats(presentation) }
                    HStack { lastStats(presentation) }
                }
            }
        }
        .foregroundStyle(.black)
        .padding(.horizontal, Space.gutter)
        .padding(.bottom, Space.xl)
    }

    @ViewBuilder private func firstStats(_ presentation: SessionDetailPresentation) -> some View {
        stat("DURATION", presentation.durationMinutes, minutes: true)
        Spacer(minLength: Space.sm)
        stat("SETS", presentation.totalSets)
    }

    @ViewBuilder private func lastStats(_ presentation: SessionDetailPresentation) -> some View {
        stat("REPS", presentation.totalReps)
        Spacer(minLength: Space.sm)
        stat("EXERCISES", presentation.exerciseRows.count, alignment: .trailing)
    }

    private func stat(_ label: String, _ value: Int, minutes: Bool = false, alignment: HorizontalAlignment = .leading) -> some View {
        VStack(alignment: alignment, spacing: 2) {
            HStack(alignment: .lastTextBaseline, spacing: 3) {
                Text("\(value)").font(.largeTitle).tracking(-1.5)
                if minutes {
                    Text("min").font(.subheadline.monospaced())
                }
            }
            Text(label).font(.footnote.monospaced())
        }
        .accessibilityElement(children: .combine)
    }

    private var optionsMenu: some View {
        Menu {
            if let onEdit {
                Button(action: onEdit) {
                    Label("Edit workout", systemImage: "pencil")
                    if !canEdit {
                        Text("Finish your current workout first")
                    }
                }
                .disabled(!canEdit)
            }
            if let onDelete {
                if timingController != nil {
                    Button("Edit date and duration", systemImage: "clock") { showsTiming = true }
                        .disabled(!canEdit)
                }
                Button(role: .destructive, action: onDelete) {
                    Label("Delete workout", systemImage: "trash")
                }
            }
        } label: {
            Label("Workout options", systemImage: "ellipsis")
        }
        .accessibilityIdentifier("sessionDetailOptions")
        .sheet(isPresented: $showsTiming) {
            if let timingController, let onTimingSaved {
                HistoryWorkoutSheet(controller: timingController, day: session.date, session: session,
                                    onSaved: onTimingSaved)
            }
        }
    }

    private func loadComparison(
        for presentation: SessionDetailPresentation
    ) -> WorkoutLoadComparison? {
        guard let sessionAnalytics else { return nil }
        return WorkoutLoadComparison.make(
            current: presentation.currentLoadTrace,
            baseline: sessionAnalytics.workoutLoadBaseline
        )
    }
}

private struct ExerciseDetailRow: View {
    let presentation: SessionDetailPresentation.ExerciseRow
    let unit: WeightUnit
    let isPR: Bool
    let number: Int
    let showsContribution: Bool

    private var exercise: Exercise {
        presentation.exercise
    }

    private var mode: TrackingMode {
        exercise.trackingMode
    }

    private var orderedSets: [WorkoutSet] {
        presentation.orderedSets
    }

    private var summary: some View {
        HStack(alignment: .firstTextBaseline, spacing: Space.xs) {
            volumeCluster
            if showsContribution, let contribution = presentation.contribution, contribution.metric > 0 {
                let percentage = Int((contribution.share * 100).rounded())
                Text("· \(percentage)%")
                    .font(.footnote.monospaced())
                    .foregroundStyle(Ink.secondary)
                    .accessibilityLabel("\(percentage) percent of workout \(contribution.isDuration ? "timed work" : "volume")")
            }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.md) {
            VStack(alignment: .leading, spacing: Space.sm) {
                HStack(alignment: .firstTextBaseline) {
                    Text(exercise.name)
                        .font(.title3.weight(.semibold)).tracking(-0.5)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if isPR {
                        Text("PR").font(.footnote.monospaced().bold())
                            .padding(.horizontal, 5).padding(.vertical, 2)
                            .foregroundStyle(.black).background(Tint.primary)
                            .accessibilityLabel("Personal record")
                    }
                }
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline) {
                        category
                        Spacer()
                        summary
                    }
                    VStack(alignment: .leading, spacing: Space.xs) {
                        category
                        summary
                    }
                }
            }
            .accessibilityElement(children: .combine)
            if !orderedSets.isEmpty {
                Divider()
                VStack(spacing: Space.md) {
                    ForEach(Array(orderedSets.enumerated()), id: \.element.id) { index, set in
                        setRow(set, number: index + 1)
                    }
                }
            }
            if let adherence = presentation.adherence, !adherence.isOnPlan {
                Divider()
                HStack(alignment: .firstTextBaseline) {
                    Text("Top set vs plan").font(.subheadline).foregroundStyle(Ink.secondary)
                    Spacer()
                    AdherenceBadge(adherence: adherence, unit: unit)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .padding(Space.lg)
        .contentCard()
    }

    private var category: some View {
        HStack {
            Text(String(format: "%02d / %@", number, exercise.group.displayName.uppercased()))
                .font(.footnote.monospaced())
                .foregroundStyle(Ink.secondary)
            if let tag = presentation.supersetTag {
                SupersetTag(tag: tag)
            }
        }
    }

    @ScaledMetric(relativeTo: .body) private var repsWidth = 30.0

    private func setRow(_ set: WorkoutSet, number: Int) -> some View {
        let best = set.id == presentation.topSetID
        let weight = exercise.trackedWeight(set.weight)
        let load = exercise.loadMode.loggedLoadLabel(weight, unit: unit, includeUnit: true)
        return HStack(alignment: .firstTextBaseline, spacing: Space.sm) {
            Text(String(format: "SET %02d", number))
                .font(.footnote.monospaced())
                .foregroundStyle(best ? Tint.primaryText : Ink.secondary)
                .accessibilityLabel("Set \(number)\(best ? ", top set" : "")")
            Spacer(minLength: 0)
            if !set.isCompleted {
                Text("Skipped").foregroundStyle(Ink.tertiary)
            } else if mode == .duration {
                if weight > 0, let load {
                    Text(load)
                    Text("·").foregroundStyle(Ink.tertiary)
                }
                Text(DurationFormatter.string(set.duration))
            } else if let load {
                Text(load)
                Text("×").foregroundStyle(best ? Tint.primaryText : Ink.tertiary)
                Text("\(set.reps)").frame(minWidth: repsWidth, alignment: .trailing)
            } else {
                Text(CountLabel.string(set.reps, "rep"))
            }
        }
        .font(.body.monospacedDigit().weight(best ? .semibold : .regular))
        .foregroundStyle(best ? Tint.primaryText : Ink.primary)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var volumeCluster: some View {
        switch mode {
        case .reps:
            if !exercise.supportsReceiptTonnage {
                let reps = presentation.completedReps
                if reps > 0 {
                    Text(CountLabel.string(reps, "rep"))
                        .font(Typography.metricInline)
                        .foregroundStyle(Ink.secondary)
                        .monospacedDigit()
                }
            } else if presentation.receiptTonnage > 0 {
                HStack(alignment: .lastTextBaseline, spacing: 3) {
                    Text(WeightFormatter.volumeValue(presentation.receiptTonnage, unit: unit))
                        .font(Typography.metricInline)
                        .foregroundStyle(Ink.secondary)
                        .monospacedDigit()
                    Text(unit.symbol)
                        .font(Typography.metricMicro)
                        .foregroundStyle(Ink.quaternary)
                }
            }
        case .duration:
            if presentation.completedDuration > 0 {
                HStack(alignment: .lastTextBaseline, spacing: 3) {
                    Text(DurationFormatter.compact(presentation.completedDuration))
                        .font(Typography.metricInline)
                        .foregroundStyle(Ink.secondary)
                        .monospacedDigit()
                    Text(exercise.modality.durationLabelLowercased)
                        .font(Typography.metricMicro)
                        .foregroundStyle(Ink.quaternary)
                }
            }
        }
    }
}

#Preview {
    NavigationStack {
        SessionDetailScreen(session: WorkoutSession.sampleCompleted)
    }
    .preferredColorScheme(.dark)
}
