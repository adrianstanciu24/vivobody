//
//  WorkoutSummaryCard.swift
//  vivobody
//
//  The (N+1)th page in the ActiveWorkout SwipePager — the session
//  "receipt," reached by swiping past the last exercise. Built in the
//  same instrument language as the exercise pages: full-bleed on
//  black, no card, type and whitespace doing the work.
//
//  Architecture:
//    • A tiny status kicker — "In progress" (Volt) / "Complete" (gold).
//    • The HERO: comparable volume, unloaded repetitions, or timed work
//      as a huge monospaced numeral, with partial/unavailable state kept
//      explicit and shown immediately at its final value.
//    • A StatStrip for the core counts (duration, sets, reps, timed) —
//      the same grammar as the History receipt, ruled top and bottom
//      into a band — with the intensity line (density, hard sets) as
//      a dim footer note beneath.
//    • On a completed receipt, a cumulative comparable-load chart against
//      the cached archive average, separated from the receipt metrics.
//    • The exercise list as type rows divided by hairlines, each with
//      its honest work metric and the same gold/dim set pips used on the pages.
//    • Words for verbs: "Add exercise" and a gold "Finish workout"
//      verb button (finishing the session is a completion).
//
//  Two modes share the layout: in-progress (swiped here mid-workout;
//  "Finish early" opens the end-workout confirmation) and complete
//  (every set logged → "Finish workout" appears, success haptic).
//
//  On a wide window the receipt (status through the load comparison)
//  leads and the exercise list with its actions trails; each lane scrolls
//  alone.
//

import SwiftUI
import VivoKit

struct WorkoutSummaryCard: View {
    @Bindable var session: WorkoutSession

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @AppStorage(SettingsKey.weightUnit)
    private var unitRaw: String = SettingsDefaults.weightUnit

    private var unit: WeightUnit {
        WeightUnit(rawValue: unitRaw) ?? .lb
    }

    /// Optional dismiss callback from the parent shell. When provided
    /// and the workout is complete, the gold finish verb appears.
    var onDone: (() -> Void)? = nil

    /// Opens the parent's end-workout confirmation. When provided and the
    /// workout is incomplete, a neutral "Finish early" button appears so
    /// the receipt never dead-ends.
    var onFinishEarly: (() -> Void)? = nil

    /// Optional add-exercise callback. When provided (and not
    /// historical), an "Add exercise" word-button renders above the finish button.
    var onAddExercise: (() -> Void)? = nil

    /// When true, renders the real final totals without the count-up
    /// or success haptic. Reserved for non-celebratory review.
    var isHistorical: Bool = false

    /// An archived workout open for changes: the status reads "Editing" and
    /// Done always closes the editor, whatever is left unlogged.
    var isEditing: Bool = false

    /// Cached archive comparison supplied by the parent. It appears only on
    /// the completed receipt and never owns a store query itself.
    var loadComparison: WorkoutLoadComparison? = nil

    /// The page's two lanes on a wide window; nil keeps the phone column.
    var lanes: DashboardLanes? = nil

    /// Duration count-up state lives on `session` (not @State) so it
    /// survives view remounts — e.g. minimizing to the MiniBar and
    /// re-expanding.
    private var animatedMinutes: Double {
        get { session.summaryAnimatedMinutes }
        nonmutating set { session.summaryAnimatedMinutes = newValue }
    }

    private var didCelebrate: Bool {
        get { session.summaryDidCelebrate }
        nonmutating set { session.summaryDidCelebrate = newValue }
    }

    private var displayMinutes: Double {
        isHistorical || reduceMotion ? session.duration / 60 : animatedMinutes
    }

    private var receiptMetric: WorkoutReceiptMetric {
        session.primaryReceiptMetric(unit: unit, volumeDisplayStyle: .full)
    }

    private var isComplete: Bool {
        session.isAllComplete
    }

    var body: some View {
        Group {
            if let lanes {
                WorkoutLaneSplit(lanes: lanes, scrolls: true, fillsScrollHeight: true) {
                    receipt
                        .padding(.top, Space.lg)
                        .padding(.bottom, Space.xl)
                } trailing: {
                    exercisesAndActions
                        .padding(.top, Space.lg + Space.xs)
                        .padding(.bottom, Space.xl)
                }
            } else {
                column
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onChange(of: session.activeExerciseIndex, initial: true) { _, newIndex in
            if !isHistorical, newIndex == session.orderedExercises.count {
                playEntrance()
            }
        }
    }

    private var column: some View {
        GeometryReader { geo in
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    receipt

                    exercisesAndActions
                        .padding(.top, Space.xl)
                }
                .padding(.top, Space.lg)
                .padding(.bottom, Space.xl)
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(minHeight: geo.size.height, alignment: .top)
            }
            .contentMargins(.horizontal, Space.gutter, for: .scrollContent)
            .scrollBounceBehavior(.basedOnSize, axes: .vertical)
        }
    }

    /// Status, hero metric, stat band, intensity line, and the completed
    /// load comparison.
    private var receipt: some View {
        VStack(alignment: .leading, spacing: 0) {
            statusKicker
                .padding(.top, Space.xs)
                .powerOn(0)

            heroMetric
                .padding(.top, Space.xl)
                .powerOn(1)

            statBand
                .padding(.top, Space.md)
                .powerOn(2)

            if SessionIntensityLine.hasContent(session) {
                SessionIntensityLine(session: session, unit: unit)
                    .padding(.top, Space.md)
                    .powerOn(2)
            }

            if isComplete, let loadComparison {
                Rectangle()
                    .fill(Surface.edge)
                    .frame(height: 1)
                    .padding(.top, Space.xl)
                    .accessibilityHidden(true)

                WorkoutLoadComparisonChart(
                    comparison: loadComparison,
                    unit: unit
                )
                .padding(.top, Space.lg)
                .powerOn(3)
            }
        }
    }

    /// The exercise list, then the actions at the bottom of the space left.
    private var exercisesAndActions: some View {
        VStack(alignment: .leading, spacing: 0) {
            exerciseList
                .powerOn(4)

            Spacer(minLength: Space.xl)

            actionArea
                .padding(.top, Space.xl)
                .powerOn(5)
        }
        .frame(maxHeight: .infinity, alignment: .top)
    }

    // MARK: - Status + hero

    private var statusKicker: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(isEditing ? "Editing" : (isComplete ? "Complete" : "In progress"))
                .panelLegendType()
                .foregroundStyle(Tint.primaryText)
            if isHistorical {
                Text(dateString)
                    .font(Typography.caption)
                    .foregroundStyle(Ink.tertiary)
            }
        }
    }

    private var heroMetric: some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            HStack(alignment: .lastTextBaseline, spacing: Space.sm) {
                Text(receiptMetric.value)
                    .font(Typography.metricHero)
                    .foregroundStyle(Ink.primary)
                    .monospacedDigit()
                if let qualifier = receiptMetric.qualifier {
                    Text(qualifier)
                        .font(Typography.metricInline)
                        .foregroundStyle(Ink.secondary)
                }
                if let metricUnit = receiptMetric.unit {
                    Text(metricUnit)
                        .font(Typography.metricInline)
                        .foregroundStyle(Ink.tertiary)
                }
            }
            Text(receiptMetric.label)
                .panelLegend()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(receiptMetric.accessibilityLabel)
    }

    /// The stat strip bracketed by hairlines — a ruled band on the
    /// receipt. The rules are the same weight as the exercise seams
    /// below, so the column reads as one continuous ledger instead of
    /// the strip floating in whitespace.
    private var statBand: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(Surface.edge)
                .frame(height: 1)
                .accessibilityHidden(true)
            SummaryDurationStatStrip(
                minutes: displayMinutes,
                finalMinutes: Int((session.duration / 60).rounded()),
                stats: summaryStats
            )
            // The strip's vertical dividers are height-flexible
            // Rectangles; in this screen-height VStack they soak up
            // spare space and inflate the band. Pin the strip to
            // its content height so only the Spacer below expands.
            .fixedSize(horizontal: false, vertical: true)
            .padding(.vertical, Space.md)
            Rectangle()
                .fill(Surface.edge)
                .frame(height: 1)
                .accessibilityHidden(true)
        }
    }

    /// The core counts as a StatStrip — the same value-over-label
    /// grammar the History receipt uses, so the live summary and the
    /// record agree. Duration is supplied by the animatable strip;
    /// a partial session reads "12/15" over SETS.
    private var summaryStats: [Stat] {
        var stats = [
            Stat(value: setsValue, label: "Sets"),
        ]
        if session.totalReps > 0 {
            stats.append(Stat(value: "\(session.totalReps)", label: "Reps"))
        }
        if session.totalTimedWork > 0 {
            stats.append(Stat(value: DurationFormatter.compact(session.totalTimedWork), label: "Timed"))
        }
        return stats
    }

    private var setsValue: String {
        session.totalPlannedSets != session.totalSets
            ? "\(session.totalSets)/\(session.totalPlannedSets)"
            : "\(session.totalSets)"
    }

    // MARK: - Exercise list

    private var exerciseList: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(session.orderedExercises.enumerated()), id: \.element.id) { idx, exercise in
                if idx > 0 {
                    // A linked seam wears the superset accent so the
                    // pair reads as one bracket on the receipt.
                    Rectangle()
                        .fill(isLinkedSeam(before: idx) ? Tint.inProgress.opacity(0.35) : Surface.edge)
                        .frame(height: 1)
                        .accessibilityHidden(true)
                }
                exerciseRow(for: exercise)
            }
        }
    }

    private func isLinkedSeam(before index: Int) -> Bool {
        SupersetGrouping.isSeamLinked(at: index - 1, in: session.orderedExercises)
    }

    private func exerciseRow(for exercise: Exercise) -> some View {
        let exerciseSets = exercise.orderedSets
        let completedSetCount = exerciseSets.filter(\.isCompleted).count

        return HStack(alignment: .center, spacing: Space.md) {
            VStack(alignment: .leading, spacing: 2) {
                Text(exercise.group.displayName)
                    .font(Typography.caption)
                    .foregroundStyle(Ink.tertiary)
                HStack(spacing: Space.xs) {
                    // The same chain glyph + A1 tag the cards and the
                    // template editor use — superset membership is part
                    // of the record, so the receipt shows it too.
                    if let tag = session.supersetTag(for: exercise) {
                        Image(systemName: "link")
                            .font(Typography.caption)
                            .foregroundStyle(Tint.primaryText)
                            .accessibilityHidden(true)
                        Text(tag)
                            .font(Typography.caption)
                            .monospacedDigit()
                            .foregroundStyle(Tint.primaryText)
                            .accessibilityLabel("Superset position \(tag)")
                    }
                    Text(exercise.name)
                        .font(Typography.sectionHeading)
                        .foregroundStyle(Ink.primary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .layoutPriority(1)

            Spacer(minLength: Space.sm)

            Text(exerciseTotalLabel(for: exercise))
                .font(Typography.metricUnit)
                .foregroundStyle(Ink.secondary)
                .monospacedDigit()
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)

            summaryPips(for: exerciseSets)
        }
        .padding(.vertical, Space.md)
        .accessibilityElement(children: .combine)
        .accessibilityValue("\(completedSetCount) of \(exerciseSets.count) sets completed")
    }

    private func exerciseTotalLabel(for exercise: Exercise) -> String {
        if exercise.trackingMode == .duration {
            let total = exercise.sets
                .filter(\.isCompleted)
                .reduce(0) { $0 + $1.duration }
            return DurationFormatter.compact(total)
        }
        guard let volume = exercise.completedReceiptTonnage else {
            let reps = exercise.sets
                .filter(\.isCompleted)
                .reduce(0) { $0 + $1.reps }
            return CountLabel.string(reps, "rep")
        }
        return WeightFormatter.volumeString(volume, unit: unit)
    }

    private func summaryPips(for sets: [WorkoutSet]) -> some View {
        HStack(spacing: Space.sm) {
            ForEach(sets) { set in
                if set.isCompleted {
                    Circle()
                        .fill(Tint.complete)
                        .frame(width: 8, height: 8)
                } else {
                    Circle()
                        .strokeBorder(Ink.quaternary, lineWidth: 1.5)
                        .frame(width: 8, height: 8)
                }
            }
        }
        .accessibilityHidden(true)
    }

    // MARK: - Actions

    private var actionArea: some View {
        VStack(spacing: Space.md) {
            if !isHistorical, let onAddExercise {
                addExerciseButton(onAddExercise: onAddExercise)
            }
            if isEditing, let onDone {
                doneButton(onDone: onDone)
            } else if isComplete, let onDone {
                doneButton(onDone: onDone)
            } else if !isHistorical, let onFinishEarly {
                finishEarlyButton(onFinishEarly: onFinishEarly)
            }
        }
    }

    private func addExerciseButton(onAddExercise: @escaping () -> Void) -> some View {
        Button {
            Haptics.soft()
            onAddExercise()
        } label: {
            Text("Add exercise")
                .font(Typography.title)
                .foregroundStyle(Ink.primary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .glassTinted(interactive: true, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
                        .stroke(Surface.edgeBright, lineWidth: 1)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Add another exercise")
    }

    /// The finish action — completing the whole session, so it wears
    /// the completion accent (gold) and the same verb shape as the
    /// per-set button.
    private func doneButton(onDone: @escaping () -> Void) -> some View {
        Button {
            if isEditing {
                Haptics.soft()
            } else {
                Haptics.finale()
            }
            onDone()
        } label: {
            HStack(alignment: .center, spacing: 0) {
                Text(isEditing ? "Done editing" : "Finish workout")
                    .font(Typography.title)
                    .tracking(0.4)
                    .foregroundStyle(Tint.onAccent)
                Spacer(minLength: 8)
                Image(systemName: "checkmark")
                    .font(Typography.headline)
                    .foregroundStyle(Tint.onAccent)
            }
            .padding(.horizontal, Space.xxl)
            .padding(.vertical, Space.xl)
            .frame(maxWidth: .infinity)
            .coloredGlassControl(cornerRadius: Radius.card, fill: Tint.complete, interactive: true)
            .shadow(color: Tint.complete.opacity(0.40), radius: 22, y: 9)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isEditing ? "Done editing" : "Finish workout and return to home")
    }

    /// The exit for an unfinished session. Neutral rather than gold: it
    /// is not a completion, and it only opens the end-workout confirmation.
    private func finishEarlyButton(onFinishEarly: @escaping () -> Void) -> some View {
        let title = session.totalSets > 0 ? "Finish early" : "Discard workout"
        let detail = session.totalSets > 0
            ? "\(session.totalSets) of \(session.totalPlannedSets) sets"
            : "No sets logged"
        return Button {
            Haptics.caution()
            onFinishEarly()
        } label: {
            VStack(spacing: 2) {
                Text(title)
                    .font(Typography.title)
                    .foregroundStyle(Ink.primary)
                Text(detail)
                    .font(Typography.caption)
                    .foregroundStyle(Ink.secondary)
                    .monospacedDigit()
            }
            .frame(maxWidth: .infinity, minHeight: Space.tapMin)
            .padding(.vertical, Space.md)
            .glassTinted(interactive: true, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
                    .stroke(Surface.edgeBright, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityValue(detail)
    }

    // MARK: - Derived strings

    private var dateString: String {
        WorkoutDateLine.dayAndTime(session.completedAt ?? session.startedAt)
    }

    // MARK: - Entrance animation

    private func playEntrance() {
        let fromMin = animatedMinutes
        let targetMin = session.duration / 60

        let minChanged = abs(targetMin - fromMin) >= 0.5

        if !minChanged {
            return
        }

        let isFirstVisit = fromMin == 0
        let minDuration = isFirstVisit ? 0.9 : 0.5

        withAnimation(
            reduceMotion ? nil : .timingCurve(1.0 / 3, 1, 2.0 / 3, 1, duration: minDuration).delay(0.18),
            completionCriteria: .logicallyComplete
        ) {
            animatedMinutes = targetMin
        } completion: {
            if isComplete, !isEditing, !didCelebrate {
                Haptics.success()
                didCelebrate = true
            }
        }
    }
}

/// Interpolates every displayed minute while VoiceOver reads only the final duration.
private struct SummaryDurationStatStrip: View, Animatable {
    var minutes: Double
    let finalMinutes: Int
    let stats: [Stat]

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var animatableData: Double {
        get { minutes }
        set { minutes = newValue }
    }

    var body: some View {
        let isUnderAMinute = finalMinutes == 0
        let duration = Stat(
            value: isUnderAMinute ? "< 1" : "\(reduceMotion ? finalMinutes : Int(minutes.rounded()))",
            unit: "min",
            label: "Duration",
            accessibilityLabel: isUnderAMinute ? "Duration, under 1 min" : "Duration, \(finalMinutes) min"
        )
        StatStrip(stats: [duration] + stats, edgeAligned: true)
            // Interpolated frames replace the text directly, without nested cell transitions.
            .transaction {
                $0.animation = nil
                $0.disablesAnimations = true
            }
    }
}

#Preview("Summary · complete") {
    let session = WorkoutSession.sampleCompleted
    session.activeExerciseIndex = session.orderedExercises.count
    return WorkoutSummaryCard(session: session, onDone: {}, onAddExercise: {})
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black.ignoresSafeArea())
        .preferredColorScheme(.dark)
}

#Preview("Summary · in progress") {
    let session = WorkoutSession.sample
    if let first = session.orderedExercises.first {
        let setsInOrder = first.orderedSets
        if setsInOrder.count >= 2 {
            setsInOrder[0].isCompleted = true
            setsInOrder[1].isCompleted = true
        }
    }
    session.activeExerciseIndex = session.orderedExercises.count
    return WorkoutSummaryCard(session: session, onFinishEarly: {}, onAddExercise: {})
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black.ignoresSafeArea())
        .preferredColorScheme(.dark)
}
