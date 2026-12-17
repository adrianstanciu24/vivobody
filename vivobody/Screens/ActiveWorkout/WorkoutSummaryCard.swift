//
//  WorkoutSummaryCard.swift
//  vivobody
//
//  The (N+1)th page in the ActiveWorkout SwipePager — the session
//  "receipt," reached by swiping past the last exercise. Built in the
//  same instrument language as the exercise pages: full-bleed on
//  black, no card, type and whitespace doing the work.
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
    /// and the workout is complete, the finish verb appears.
    var onDone: (() -> Void)? = nil

    /// Opens the parent's end-workout confirmation. When provided and the
    /// workout is incomplete, a neutral "Finish early" button appears so
    /// the receipt never dead-ends.
    var onFinishEarly: (() -> Void)? = nil

    /// Optional add-exercise callback. When provided (and not
    /// historical), an "Add exercise" word-button renders above the finish button.
    var onAddExercise: (() -> Void)? = nil

    var onSelectExercise: ((Int) -> Void)?

    /// When true, renders the real final totals without the count-up
    /// or success haptic. Reserved for non-celebratory review.
    var isHistorical: Bool = false

    /// Done always closes the editor, whatever is left unlogged.
    var isEditing: Bool = false

    /// Cached archive comparison supplied by the parent. It appears only on
    /// the completed receipt and never owns a store query itself.
    var loadComparison: WorkoutLoadComparison? = nil

    /// The page's two lanes on a wide window; nil keeps the phone column.
    var lanes: DashboardLanes? = nil
    var sculpture: WorkoutSculpture?

    private var showsReveal: Bool {
        sculpture != nil && !isHistorical && !isEditing && isComplete
    }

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
        isHistorical || isEditing || reduceMotion ? session.duration / 60 : animatedMinutes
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
                VStack(spacing: Space.sm) {
                    column
                    if isComplete, !isEditing, let onDone {
                        doneButton(onDone: onDone)
                            .padding(.horizontal, Space.gutter)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        // The pager slides in the already-mounted receipt. Don't crossfade
        // its previous partial totals over the completed ones during the slide.
        .animation(nil, value: showsReveal)
        .onChange(of: session.activeExerciseIndex, initial: true) { _, newIndex in
            if !isHistorical, !isEditing, newIndex == session.orderedExercises.count {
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

    private var receipt: some View {
        VStack(alignment: .leading, spacing: 0) {
            receiptHeader
                .padding(.top, Space.xs)
                .powerOn(0)

            if showsReveal, let sculpture {
                WorkoutReveal(session: session, sculpture: sculpture)
            }

            heroMetric
                .padding(.top, showsReveal ? Space.xs : Space.xl)
                .powerOn(1)

            statBand
                .padding(.top, Space.md)
                .powerOn(2)

            if SessionIntensityLine.hasContent(session) {
                SessionIntensityLine(session: session, unit: unit)
                    .padding(.top, Space.md)
                    .powerOn(2)
            }
        }
    }

    /// The exercise list, then the actions at the bottom of the space left.
    private var exercisesAndActions: some View {
        VStack(alignment: .leading, spacing: 0) {
            exerciseList
                .powerOn(3)

            Spacer(minLength: Space.xl)

            actionArea
                .padding(.top, Space.xl)
                .powerOn(4)
        }
        .frame(maxHeight: .infinity, alignment: .top)
    }

    // MARK: - Status + hero

    private var receiptHeader: some View {
        let title = session.distinctMuscleGroupsInOrder.workoutTitle
        return VStack(alignment: .leading, spacing: Space.xs) {
            if !isEditing {
                Text(isComplete ? "Workout complete" : "In progress")
                    .panelLegendType()
                    .foregroundStyle(Tint.primaryText)
            }
            Text(title.uppercased())
                .font(.largeTitle.bold())
                .tracking(-1.2)
                .foregroundStyle(Ink.primary)
                .accessibilityLabel(title)
                .accessibilityAddTraits(.isHeader)
            Text(WorkoutDateLine.dayAndTime(session.date))
                .font(.subheadline.monospaced())
                .foregroundStyle(Ink.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            Canvas { context, size in
                var dots = Path()
                for x in stride(from: size.width - 3, through: 0, by: -6) {
                    for y in stride(from: 0.0, to: size.height, by: 6) {
                        dots.addEllipse(in: CGRect(x: x, y: y, width: 2, height: 2))
                    }
                }
                context.fill(dots, with: .linearGradient(
                    Gradient(colors: [.clear, Tint.primary.opacity(0.55)]),
                    startPoint: CGPoint(x: size.width * 0.45, y: 0),
                    endPoint: CGPoint(x: size.width, y: 0)
                ))
            }
            .accessibilityHidden(true)
        }
    }

    @ViewBuilder private var heroMetric: some View {
        let metric = receiptMetric
        if isComplete, metric.kind == .volume(.complete), let loadComparison {
            WorkoutLoadComparisonChart(comparison: loadComparison, unit: unit, receipt: metric, readoutSize: 64)
        } else {
            ReceiptReadout(metric: metric, readoutSize: 64)
        }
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
            HStack {
                Text("Exercises")
                    .font(.title2.bold())
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Text(String(format: "%02d", session.orderedExercises.count))
                    .font(Typography.metricUnit)
                    .foregroundStyle(Ink.secondary)
            }
            .padding(.bottom, Space.sm)
            Divider()
            ForEach(Array(session.orderedExercises.enumerated()), id: \.element.id) { idx, exercise in
                if idx > 0 {
                    // A linked seam wears the superset accent so the
                    // pair reads as one bracket on the receipt.
                    Rectangle()
                        .fill(isLinkedSeam(before: idx) ? Tint.inProgress.opacity(0.35) : Surface.edge)
                        .frame(height: 1)
                        .accessibilityHidden(true)
                }
                exerciseRow(for: exercise, index: idx)
            }
        }
    }

    private func isLinkedSeam(before index: Int) -> Bool {
        SupersetGrouping.isSeamLinked(at: index - 1, in: session.orderedExercises)
    }

    private func exerciseRow(for exercise: Exercise, index: Int) -> some View {
        let sets = exercise.orderedSets
        let completed = sets.filter(\.isCompleted).count
        let total = exerciseTotalLabel(for: exercise)
        let tag = session.supersetTag(for: exercise)
        return Button {
            onSelectExercise?(index)
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: Space.md) {
                Text(String(format: "%02d", index + 1))
                    .font(Typography.metricMicro)
                    .foregroundStyle(Ink.secondary)
                VStack(alignment: .leading, spacing: Space.xs) {
                    HStack(alignment: .firstTextBaseline, spacing: Space.xs) {
                        if let tag {
                            Label(tag, systemImage: "link")
                                .font(Typography.caption)
                                .foregroundStyle(Tint.primaryText)
                        }
                        Text(exercise.name)
                            .font(Typography.sectionHeading)
                            .foregroundStyle(Ink.primary)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right")
                            .font(.caption)
                            .foregroundStyle(Ink.tertiary)
                    }
                    ViewThatFits(in: .horizontal) {
                        HStack {
                            summaryPips(for: sets)
                            Spacer()
                            Text(total)
                        }
                        VStack(alignment: .leading, spacing: Space.xs) {
                            Text("\(completed)/\(sets.count) sets")
                            Text(total)
                        }
                    }
                    .font(Typography.metricUnit)
                    .foregroundStyle(Ink.secondary)
                }
            }
            .padding(.vertical, Space.md)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel([exercise.group.displayName, tag.map { "Superset position \($0)" }, exercise.name, total]
            .compactMap(\.self).joined(separator: ", "))
        .accessibilityValue("\(completed) of \(sets.count) sets completed")
        .accessibilityHint("Go to exercise")
    }

    private func exerciseTotalLabel(for exercise: Exercise) -> String {
        if exercise.trackingMode == .duration {
            return DurationFormatter.compact(exercise.completedDuration)
        }
        guard let volume = exercise.completedReceiptTonnage else {
            return CountLabel.string(exercise.completedReps, "rep")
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
            if isEditing || isComplete, let onDone {
                if lanes != nil || isEditing {
                    doneButton(onDone: onDone)
                }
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

    private func doneButton(onDone: @escaping () -> Void) -> some View {
        PrimaryActionButton(
            instrument: true,
            title: isEditing ? "Done editing" : "Finish workout",
            icon: "checkmark", accent: Ink.training,
            feedback: { isEditing ? Haptics.soft() : Haptics.finale() },
            action: onDone
        )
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
