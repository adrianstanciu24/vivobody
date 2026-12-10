//
//  PRCelebration.swift
//  vivobody
//
//  Personal-record moment. This is the one place the *complete*
//  accent (gold) gets to take the whole screen — you earned it.
//
//  Form (instrument language):
//    • Full-bleed black. No medallion, no glass, no sparks, no bloom.
//    • The value is the hero: a huge monospaced GOLD numeral.
//    • A tiny "Personal record" kicker above, a mono detail line below,
//      and a single gold hairline that draws in under the number.
//
//  The "moment" comes from motion + sound + haptics, not ornament: the
//  authored PR progression and swell begin together on entrance, the
//  number lands with a silent haptic slam, then detail settles and the
//  prompt takes a calm breath. Tap anywhere to continue.
//
//  On a wide window the record sits in the trailing lane and the record it
//  replaced sits in the leading lane, so the fold divides before and after.
//
//  Use:
//      content.overlay {
//          PRCelebration(
//              isPresented: $show,
//              title: "Personal record",
//              value: "225",
//              unit: "lb",
//              detail: "Bench press · New max"
//          )
//      }
//

import SwiftUI
import UIKit
import VivoKit

/// What a personal record replaced.
nonisolated enum PRCelebrationBaseline: Equatable {
    case previous(value: String, unit: String?)
    /// The first valid performance of the exercise.
    case first
}

struct PRCelebration: View {
    @Binding var isPresented: Bool
    let title: String
    let value: String
    var unit: String? = nil
    var detail: String? = nil
    /// The horizontal extent, in the presenter's safe-area coordinates, that
    /// the content centers in, so no digit sits on a fold. The backdrop still
    /// covers the whole window. Nil centers across the window.
    var contentExtent: ClosedRange<CGFloat>? = nil
    /// The record this one replaced. Shows only with `baselineExtent`.
    var baseline: PRCelebrationBaseline? = nil
    /// The horizontal extent for the baseline, in the same coordinates as
    /// `contentExtent`. Nil hides the baseline.
    var baselineExtent: ClosedRange<CGFloat>? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var backdropVisible: Bool = false
    @State private var titleVisible: Bool = false
    @State private var valueScale: CGFloat = 0.55
    @State private var valueVisible: Bool = false
    @State private var underlineProgress: CGFloat = 0
    @State private var detailVisible: Bool = false
    @State private var promptVisible: Bool = false
    @State private var isDismissing: Bool = false
    @AccessibilityFocusState private var isAccessibilityFocused: Bool

    /// Cancellable owners of the entrance choreography and the
    /// dismiss fade so either can be aborted cleanly when the
    /// view leaves the hierarchy or a new sequence starts.
    @State private var sequenceTask: Task<Void, Never>? = nil
    @State private var dismissTask: Task<Void, Never>? = nil

    var body: some View {
        if isPresented {
            ZStack {
                // Beside a baseline, show-through from the workout would
                // compete with the dim previous record.
                Surface.background
                    .opacity(backdropVisible ? (shownBaseline == nil ? 0.96 : 1) : 0)
                    .ignoresSafeArea()

                if let shownBaseline, let baselineExtent {
                    baselineStack(shownBaseline)
                        .horizontallyPlaced(in: baselineExtent)
                }

                centerStack
                    .horizontallyPlaced(in: contentExtent)

                VStack {
                    Spacer()
                    prompt
                        .padding(.bottom, 64)
                }
                .horizontallyPlaced(in: contentExtent)
            }
            // A lane is measured inside the horizontal safe area, so keep
            // that inset when placing content in one.
            .ignoresSafeArea(edges: contentExtent == nil ? .all : .vertical)
            .contentShape(Rectangle())
            // Tap (not swipe) to dismiss — claims every gesture so the
            // celebration is its own modal moment.
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onEnded { value in
                        let drift = max(
                            abs(value.translation.width),
                            abs(value.translation.height)
                        )
                        if drift < 10 {
                            dismiss()
                        }
                    }
            )
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(title)
            .accessibilityValue(accessibilitySummary)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { dismiss() }
            .accessibilityAction(named: "Continue") { dismiss() }
            .accessibilityHint("Double tap to continue")
            .accessibilityFocused($isAccessibilityFocused)
            .focusable()
            .onAppear {
                startSequence()
                Task { @MainActor in
                    await Task.yield()
                    isAccessibilityFocused = true
                    UIAccessibility.post(notification: .screenChanged, argument: nil)
                }
            }
            .onDisappear { sequenceTask?.cancel(); dismissTask?.cancel() }
            .transition(.opacity)
        }
    }

    private var accessibilitySummary: String {
        [value + (unit.map { " \($0)" } ?? ""), detail, baselineSummary]
            .compactMap(\.self)
            .joined(separator: ". ")
    }

    private var shownBaseline: PRCelebrationBaseline? {
        baselineExtent == nil ? nil : baseline
    }

    private var baselineSummary: String? {
        switch shownBaseline {
        case let .previous(value, unit):
            "Previous best " + value + (unit.map { " \($0)" } ?? "")
        case .first:
            "First record for this exercise"
        case nil:
            nil
        }
    }

    // MARK: - Content

    private var centerStack: some View {
        VStack(spacing: Space.md) {
            Text(title)
                .panelLegendType()
                .foregroundStyle(Tint.primaryText)
                .opacity(titleVisible ? 1 : 0)
                .offset(y: titleVisible ? 0 : -6)

            HStack(alignment: .firstTextBaseline, spacing: 8) {
                ZStack(alignment: .leading) {
                    Text(SegmentDisplay.ghost(for: value))
                        .font(Typography.bigMetric)
                        .foregroundStyle(Tint.primaryText.opacity(0.08))
                        .monospacedDigit()
                        .minimumScaleFactor(0.5)
                        .lineLimit(1)
                        .accessibilityHidden(true)
                    Text(value)
                        .font(Typography.bigMetric)
                        .foregroundStyle(Tint.primaryText)
                        .monospacedDigit()
                        .minimumScaleFactor(0.5)
                        .lineLimit(1)
                        .shadow(color: Tint.complete.opacity(0.35), radius: 18)
                }
                if let unit {
                    Text(unit)
                        .font(Typography.statValue)
                        .foregroundStyle(Tint.primaryText.opacity(Opacity.emphasis))
                        .padding(.bottom, 12)
                }
            }
            .scaleEffect(reduceMotion ? 1.0 : valueScale)
            .opacity(valueVisible ? 1 : 0)

            Capsule()
                .fill(Tint.complete)
                .frame(width: 120 * underlineProgress, height: 3)
                .opacity(valueVisible ? 1 : 0)
                .accessibilityHidden(true)

            if let detail {
                Text(detail)
                    .font(Typography.metricUnit)
                    .foregroundStyle(Ink.secondary)
                    .opacity(detailVisible ? 1 : 0)
                    .offset(y: detailVisible ? 0 : 6)
            }
        }
        .padding(.horizontal, Space.gutter)
        .accessibilityElement(children: .combine)
    }

    /// The replaced record, dim and still, beside the new one. It shares the
    /// center stack's rows so the two numerals sit on one line.
    private func baselineStack(_ baseline: PRCelebrationBaseline) -> some View {
        let previous: (value: String, unit: String?)? = switch baseline {
        case let .previous(value, unit): (value, unit)
        case .first: nil
        }
        return VStack(spacing: Space.md) {
            Text("Previous best")
                .panelLegendType()
                .foregroundStyle(Ink.tertiary)

            HStack(alignment: .firstTextBaseline, spacing: 8) {
                ZStack(alignment: .leading) {
                    Text(SegmentDisplay.ghost(for: previous?.value ?? value))
                        .font(Typography.bigMetric)
                        .foregroundStyle(Ink.quaternary.opacity(0.12))
                        .monospacedDigit()
                        .minimumScaleFactor(0.5)
                        .lineLimit(1)
                    if let previous {
                        Text(previous.value)
                            .font(Typography.bigMetric)
                            .foregroundStyle(Ink.tertiary)
                            .monospacedDigit()
                            .minimumScaleFactor(0.5)
                            .lineLimit(1)
                    }
                }
                if let baselineUnit = previous?.unit {
                    Text(baselineUnit)
                        .font(Typography.statValue)
                        .foregroundStyle(Ink.quaternary)
                        .padding(.bottom, 12)
                }
            }

            Capsule()
                .fill(Ink.quaternary.opacity(0.5))
                .frame(width: 120, height: 3)

            Text(previous == nil ? "No earlier record" : "Before this set")
                .font(Typography.metricUnit)
                .foregroundStyle(Ink.tertiary)
                .opacity(detailVisible ? 1 : 0)
        }
        .padding(.horizontal, Space.gutter)
        .opacity(titleVisible ? 1 : 0)
    }

    private var prompt: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(Tint.inProgress.opacity(0.85))
                .frame(width: 5, height: 5)
                .phaseAnimator(promptVisible && !reduceMotion ? [false, true] : [false]) { content, breathing in
                    content.scaleEffect(promptVisible && !reduceMotion && breathing ? 1.02 : 1.0)
                } animation: { _ in
                    reduceMotion ? nil : .easeInOut(duration: 2.4)
                }
                .accessibilityHidden(true)
            Text("Tap to continue")
                .font(Typography.sectionLabel)
                .foregroundStyle(Ink.tertiary)
        }
        .opacity(promptVisible ? 1 : 0)
    }

    // MARK: - Choreography

    private func startSequence() {
        sequenceTask = Task { @MainActor in
            Haptics.swell(sound: .personalRecord)
            revealBackdrop()
            guard await wait(milliseconds: 180) else { return }
            revealTitle()

            // The number lands with weight.
            guard await wait(milliseconds: 120) else { return }
            // Keep the physical landing without layering the synthesized
            // slam over the authored PR recording.
            Haptics.slam(playsSound: false)
            revealValue()

            // Gold hairline draws in under the number.
            guard await wait(milliseconds: 60) else { return }
            revealUnderline()
            guard await wait(milliseconds: 220) else { return }
            revealDetail()
            guard await wait(milliseconds: 780) else { return }
            revealPrompt()
        }
    }

    private func wait(milliseconds: Int) async -> Bool {
        do {
            try await Task.sleep(for: .milliseconds(milliseconds))
            return true
        } catch {
            return false
        }
    }

    private func revealBackdrop() {
        withAnimation(reduceMotion ? .easeInOut(duration: 0.15) : .easeOut(duration: 0.32)) {
            backdropVisible = true
        }
    }

    private func revealTitle() {
        withAnimation(reduceMotion ? .easeInOut(duration: 0.15) : .spring(response: 0.42, dampingFraction: 0.85)) {
            titleVisible = true
        }
    }

    private func revealValue() {
        withAnimation(reduceMotion ? .easeInOut(duration: 0.15) : .spring(response: 0.55, dampingFraction: 0.55)) {
            valueScale = 1.0
            valueVisible = true
        }
    }

    private func revealUnderline() {
        withAnimation(reduceMotion ? .easeInOut(duration: 0.15) : .easeOut(duration: 0.6)) {
            underlineProgress = 1
        }
    }

    private func revealDetail() {
        withAnimation(reduceMotion ? .easeInOut(duration: 0.15) : .spring(response: 0.42, dampingFraction: 0.82)) {
            detailVisible = true
        }
    }

    private func revealPrompt() {
        withAnimation(reduceMotion ? .easeInOut(duration: 0.15) : .easeOut(duration: 0.5)) {
            promptVisible = true
        }
    }

    private func dismiss() {
        guard !isDismissing else { return }
        isDismissing = true
        Haptics.soft()

        sequenceTask?.cancel()

        withAnimation(reduceMotion ? .easeInOut(duration: 0.1) : .easeIn(duration: 0.28)) {
            backdropVisible = false
            titleVisible = false
            valueVisible = false
            detailVisible = false
            promptVisible = false
        }

        dismissTask = Task { @MainActor in
            do {
                try await Task.sleep(for: .milliseconds(300))
            } catch { return }
            isPresented = false
            // Reset for next presentation.
            valueScale = 0.55
            underlineProgress = 0
            isDismissing = false
        }
    }
}

// MARK: - Frozen preview helper

/// A non-animated version that renders the resting, post-entrance
/// composition. Used only by the gallery / Preview snapshot tooling
/// so the steady state can be inspected without the choreography.
struct PRCelebrationFrozen: View {
    let title: String
    let value: String
    var unit: String? = nil
    var detail: String? = nil

    var body: some View {
        ZStack {
            Color.black.opacity(0.96).ignoresSafeArea()

            VStack(spacing: Space.md) {
                Text(title)
                    .panelLegendType()
                    .foregroundStyle(Tint.primaryText)

                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    ZStack(alignment: .leading) {
                        Text(SegmentDisplay.ghost(for: value))
                            .font(Typography.bigMetric)
                            .foregroundStyle(Tint.primaryText.opacity(0.08))
                            .monospacedDigit()
                            .minimumScaleFactor(0.5)
                            .lineLimit(1)
                        Text(value)
                            .font(Typography.bigMetric)
                            .foregroundStyle(Tint.primaryText)
                            .monospacedDigit()
                            .minimumScaleFactor(0.5)
                            .lineLimit(1)
                            .shadow(color: Tint.complete.opacity(0.35), radius: 18)
                    }
                    if let unit {
                        Text(unit)
                            .font(Typography.statValue)
                            .foregroundStyle(Tint.primaryText.opacity(Opacity.emphasis))
                            .padding(.bottom, 12)
                    }
                }

                Capsule()
                    .fill(Tint.complete)
                    .frame(width: 120, height: 3)

                if let detail {
                    Text(detail)
                        .font(Typography.metricUnit)
                        .foregroundStyle(Ink.secondary)
                }
            }
            .padding(.horizontal, Space.gutter)

            VStack {
                Spacer()
                HStack(spacing: 8) {
                    Circle().fill(Tint.inProgress.opacity(0.85)).frame(width: 5, height: 5)
                    Text("Tap to continue")
                        .font(Typography.sectionLabel)
                        .foregroundStyle(Ink.tertiary)
                }
                .padding(.bottom, 64)
            }
        }
    }
}
