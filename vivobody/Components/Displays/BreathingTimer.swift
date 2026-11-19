//
//  BreathingTimer.swift
//  vivobody
//
//  The rest-timer screen. Most of a workout is rest, so this isn't a modal —
//  it's the home base between sets, and the calmest screen in the app.
//
//  Form (instrument language):
//    • Full-bleed black. No orb, no glass, no grain — type and whitespace.
//    • The TIME is the hero: a huge monospaced numeral that owns the screen.
//    • Progress is a single thin hairline bar that depletes — a gauge, not
//      a glowing ring.
//    • One accent: Volt (rest = in-progress; you're between sets). The old
//      cool→orange warm-up is gone; the haptic escalation carries urgency.
//
//  Behaviour (unchanged — sacred):
//    • The numeral breathes gently to set a calming pace; the breath roughly
//      doubles in the final 10s.
//    • At T-3, T-2, T-1 escalating haptics fire (light → medium → heavy);
//      at T-0 a success haptic lands, the breath freezes, "Go" appears.
//    • Skip and +30s are buttons. Pulling DOWN past threshold is a skip
//      shortcut and pulling UP is a +30s shortcut. Below threshold the
//      screen rubber-bands back; crossing the commit point fires
//      Haptics.selection() so you feel it without looking.
//    • A skip ends rest in one step, the same as natural expiry.
//

import SwiftUI
import UIKit
import VivoKit

struct BreathingTimer: View {
    let duration: TimeInterval
    var nextSetLabel: String? = nil
    var onComplete: () -> Void = {}
    var onSkip: () -> Void = {}
    var onExtend: (TimeInterval) -> Void = { _ in }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @AccessibilityFocusState private var readoutFocused: Bool

    @State private var endTime: Date
    @State private var totalDuration: TimeInterval
    @State private var hasFinished: Bool = false
    /// Set once the user skips, so a second tap, a late pull, or the
    /// deadline firing during the dismissal can't end rest twice.
    @State private var hasEnded: Bool = false
    @State private var hasFiredWarning: Bool = false
    @State private var lastTickSecond: Int = -1

    @State private var dragOffset: CGFloat = 0
    @State private var pastSkipThreshold: Bool = false
    @State private var pastExtendThreshold: Bool = false

    private let threshold: CGFloat = 90
    private let maxDrag: CGFloat = 140

    init(
        duration: TimeInterval,
        totalDuration: TimeInterval? = nil,
        nextSetLabel: String? = nil,
        onComplete: @escaping () -> Void = {},
        onSkip: @escaping () -> Void = {},
        onExtend: @escaping (TimeInterval) -> Void = { _ in }
    ) {
        self.duration = duration
        self.nextSetLabel = nextSetLabel
        self.onComplete = onComplete
        self.onSkip = onSkip
        self.onExtend = onExtend
        let now = Date()
        let end = now.addingTimeInterval(duration)
        let total = max(duration, totalDuration ?? duration)
        self._endTime = State(initialValue: end)
        self._totalDuration = State(initialValue: total)
    }

    var body: some View {
        Group {
            if hasFinished {
                content(progress: 1, remaining: 0)
            } else {
                TimelineView(.periodic(from: endTime.addingTimeInterval(-totalDuration.rounded(.up)), by: 1)) { context in
                    let remaining = max(0, endTime.timeIntervalSince(context.date))
                    let progress = totalDuration > 0 ? min(1, max(0, 1 - remaining / totalDuration)) : 1
                    content(progress: progress, remaining: remaining)
                        .onChange(of: Self.wholeSeconds(remaining)) { _, seconds in
                            handleSecondTick(seconds)
                        }
                }
            }
        }
        .onAppear { Haptics.prepare() }
        .task {
            await Task.yield()
            readoutFocused = true
            UIAccessibility.post(notification: .screenChanged, argument: nil)
        }
        .task(id: endTime) {
            let deadline = endTime
            do {
                try await Task.sleep(for: .seconds(max(0, deadline.timeIntervalSinceNow)))
            } catch {
                return
            }
            guard !Task.isCancelled, endTime == deadline, !hasFinished, !hasEnded else { return }
            hasFinished = true
            Haptics.success(sound: .timerExpired)
            UIAccessibility.post(notification: .announcement, argument: "Rest complete. Go.")
            onComplete()
        }
    }

    // MARK: - Content

    private func content(progress: Double, remaining: TimeInterval) -> some View {
        ZStack {
            Surface.background.ignoresSafeArea()

            VStack(alignment: .leading, spacing: 0) {
                kicker
                    .padding(.top, Space.xs)
                    .accessibilityHidden(true)

                Spacer()

                readout(progress: progress, remaining: remaining)
                if dynamicTypeSize.isAccessibilitySize {
                    inlineControls
                        .padding(.top, Space.md)
                }

                Spacer()

                // The readout's accessibility value already names the next set.
                nextLine
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, Space.gutter)
            .padding(.top, Space.lg)
            .padding(.bottom, Space.xl)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)

            if !dynamicTypeSize.isAccessibilitySize {
                edgeControls
            }
        }
        .offset(y: dragOffset)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Surface.background.ignoresSafeArea())
        .contentShape(Rectangle())
        // `.gesture` rather than `.simultaneousGesture`: a pull that starts on
        // a control button must not also fire that button's tap.
        .gesture(skipOrExtendGesture)
        .accessibilityElement(children: .contain)
    }

    /// One accessibility element for the countdown, so VoiceOver reads the
    /// time and next set together and keeps the named actions on it.
    private func readout(progress: Double, remaining: TimeInterval) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            timeHero(remaining: remaining)
            ofTotalLine
                .padding(.top, Space.sm)
            progressBar(progress: progress)
                .padding(.top, Space.lg)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Rest timer")
        .accessibilityIdentifier("restTimerOverlay")
        .accessibilityValue(accessibilityValue(remaining: Self.wholeSeconds(remaining)))
        .accessibilityAddTraits(.updatesFrequently)
        .accessibilityAction(named: skipAccessibilityLabel) { skipNow() }
        .accessibilityAction(named: "Add 30 seconds") { extend(by: 30) }
        .accessibilityFocused($readoutFocused)
        .focusable()
        .accessibilityRespondsToUserInteraction(true)
    }

    // MARK: - Pieces

    private var kicker: some View {
        HStack(spacing: Space.sm) {
            Circle()
                .fill(Tint.inProgress)
                .frame(width: 7, height: 7)
                .accessibilityHidden(true)
            Text(hasFinished ? "Go" : "Rest")
                .panelLegendType()
                .foregroundStyle(Tint.inProgress)
        }
    }

    /// The live time is an unobstructed readout. In the final 10 seconds the digits
    /// switch to Volt with a glow — the machine raising its voice —
    /// without a single glyph moving (panel discipline).
    private func timeHero(remaining: TimeInterval) -> some View {
        let urgent = !hasFinished && remaining > 0 && remaining <= 10
        return Group {
            if hasFinished {
                Text(formatted(0))
            } else {
                Text(
                    timerInterval: endTime.addingTimeInterval(-totalDuration) ... endTime,
                    countsDown: true,
                    showsHours: false
                )
            }
        }
        .font(Typography.bigMetric)
        .monospacedDigit()
        .foregroundStyle(urgent ? Tint.inProgress : Ink.primary)
        .shadow(color: urgent ? Tint.inProgress.opacity(0.35) : .clear, radius: 14)
        .phaseAnimator(reduceMotion || hasFinished ? [false] : [false, true]) { content, expanded in
            content.scaleEffect(!reduceMotion && !hasFinished && expanded ? (urgent ? 1.03 : 1.02) : 1, anchor: .leading)
        } animation: { _ in
            reduceMotion || hasFinished ? nil : .easeInOut(duration: urgent ? 1 : 2.5)
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.3), value: urgent)
    }

    private var ofTotalLine: some View {
        Text("of \(formatted(totalDuration))")
            .font(Typography.metricUnit)
            .foregroundStyle(Ink.tertiary)
            .opacity(hasFinished ? 0 : 1)
    }

    /// The rest gauge: a discrete segment ladder that depletes
    /// click-by-click as the charge drains, not a smear.
    private func progressBar(progress: Double) -> some View {
        SegmentLadder(fraction: 1 - progress, segments: 40, tint: Tint.inProgress)
    }

    /// At accessibility text sizes the edge-positioned controls would
    /// collide with the expanded next-set block, so the same buttons sit
    /// in the normal content flow under the gauge.
    private var inlineControls: some View {
        HStack(spacing: Space.md) {
            Button { skipWithFeedback() } label: {
                inlineControlLabel(skipTitle, symbol: "chevron.down", visibility: hintVisibility(dragOffset, direction: .down))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(skipAccessibilityLabel)
            .accessibilityIdentifier("restSkipButton")

            Spacer(minLength: 0)

            Button { extendWithFeedback() } label: {
                inlineControlLabel("+30s", symbol: "chevron.up", visibility: hintVisibility(dragOffset, direction: .up))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Add 30 seconds")
            .accessibilityIdentifier("restExtendButton")
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    private func inlineControlLabel(_ title: String, symbol: String, visibility: Double) -> some View {
        Label(title, systemImage: symbol)
            .font(Typography.metricUnit)
            .padding(.horizontal, Space.lg)
            .frame(minWidth: Space.tapMin, minHeight: Space.tapMin)
            .modifier(RestControlChrome(visibility: visibility, reduceMotion: reduceMotion))
    }

    @ViewBuilder
    private var nextLine: some View {
        if let nextSetLabel {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: Space.sm) {
                    Text("Next")
                        .panelLegendType()
                        .foregroundStyle(Tint.inProgress)
                    Text(nextSetLabel)
                        .font(Typography.metricUnit)
                        .foregroundStyle(Ink.secondary)
                        .lineLimit(4)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                HStack(spacing: Space.md) {
                    Text("Next")
                        .panelLegendType()
                        .foregroundStyle(Tint.inProgress)
                    Rectangle()
                        .fill(Surface.edge)
                        .frame(width: 1, height: 12)
                        .accessibilityHidden(true)
                    Text(nextSetLabel)
                        .font(Typography.metricUnit)
                        .foregroundStyle(Ink.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            }
        }
    }

    /// Skip and +30s buttons at the top and bottom edges. Each also
    /// teaches its pull shortcut: the chevron sits on the gesture side of
    /// the word (below Skip, above +30s) and drifts gently that way at
    /// idle, and the button brightens (flipping to Volt) as a pull
    /// crosses its commit threshold.
    private var edgeControls: some View {
        VStack {
            Button { skipWithFeedback() } label: {
                edgeControlLabel(
                    skipTitle,
                    symbol: "chevron.compact.down",
                    drift: 5,
                    chevronFirst: false,
                    visibility: hintVisibility(dragOffset, direction: .down)
                )
            }
            .buttonStyle(.plain)
            .accessibilityLabel(skipAccessibilityLabel)
            .accessibilityIdentifier("restSkipButton")
            .padding(.top, 120)

            Spacer()

            Button { extendWithFeedback() } label: {
                edgeControlLabel(
                    "+30s",
                    symbol: "chevron.compact.up",
                    drift: -5,
                    chevronFirst: true,
                    visibility: hintVisibility(dragOffset, direction: .up)
                )
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Add 30 seconds")
            .accessibilityIdentifier("restExtendButton")
            .padding(.bottom, 130)
        }
        // The fixed edge insets leave limited room between the controls
        // and the hero numeral, so larger sizes switch to `inlineControls`.
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }

    private func edgeControlLabel(_ title: String, symbol: String, drift: CGFloat, chevronFirst: Bool, visibility: Double) -> some View {
        VStack(spacing: Space.xs) {
            if chevronFirst {
                affordanceChevron(symbol: symbol, drift: drift)
                affordanceLabel(title)
            } else {
                affordanceLabel(title)
                affordanceChevron(symbol: symbol, drift: drift)
            }
        }
        .padding(.horizontal, Space.xl)
        .padding(.vertical, Space.xs)
        .frame(minWidth: Space.tapMin * 2, minHeight: Space.tapMin)
        .modifier(RestControlChrome(visibility: visibility, reduceMotion: reduceMotion))
    }

    private func affordanceChevron(symbol: String, drift: CGFloat) -> some View {
        Image(systemName: symbol)
            .font(.system(.title, weight: .semibold))
            .phaseAnimator(reduceMotion ? [false] : [false, true]) { content, nudged in
                content.offset(y: !reduceMotion && nudged ? drift : 0)
            } animation: { _ in
                reduceMotion ? nil : .easeInOut(duration: 1.2)
            }
            .accessibilityHidden(true)
    }

    private func affordanceLabel(_ label: String) -> some View {
        Text(label)
            .font(Typography.metricUnit)
            .tracking(0.5)
    }

    private var skipTitle: String {
        hasFinished ? "Go" : "Skip"
    }

    private var skipAccessibilityLabel: String {
        hasFinished ? "Return to workout" : "Skip rest"
    }

    private func skipWithFeedback() {
        guard !hasEnded else { return }
        Haptics.thunk()
        skipNow()
    }

    private func extendWithFeedback() {
        guard !hasEnded else { return }
        Haptics.tick()
        extend(by: 30)
    }

    // MARK: - Gesture

    private var skipOrExtendGesture: some Gesture {
        DragGesture(minimumDistance: 6)
            .onChanged { v in
                let raw = v.translation.height
                dragOffset = clampWithRubber(raw)

                let down = raw > threshold
                let up = raw < -threshold
                if down, !pastSkipThreshold {
                    pastSkipThreshold = true
                    Haptics.selection(playsSound: false)
                }
                if !down { pastSkipThreshold = false }
                if up, !pastExtendThreshold {
                    pastExtendThreshold = true
                    Haptics.selection(playsSound: false)
                }
                if !up { pastExtendThreshold = false }
            }
            .onEnded { v in
                let raw = v.translation.height
                if raw > threshold {
                    skipWithFeedback()
                } else if raw < -threshold {
                    extendWithFeedback()
                }
                if reduceMotion {
                    dragOffset = 0
                } else {
                    withAnimation(.spring(response: 0.42, dampingFraction: 0.62)) {
                        dragOffset = 0
                    }
                }
                pastSkipThreshold = false
                pastExtendThreshold = false
            }
    }

    private func clampWithRubber(_ raw: CGFloat) -> CGFloat {
        // Linear up to threshold, asymptotic decay past it.
        let sign: CGFloat = raw >= 0 ? 1 : -1
        let mag = abs(raw)
        if mag <= threshold { return raw }
        let extra = mag - threshold
        let decayed = maxDrag - threshold - (maxDrag - threshold) / (extra / 40 + 1)
        return sign * (threshold + decayed)
    }

    // MARK: - State transitions

    private func handleSecondTick(_ remaining: Int) {
        guard remaining >= 0 else { return }
        if remaining == 10, !hasFiredWarning {
            Haptics.breath()
            hasFiredWarning = true
        }
        if remaining == lastTickSecond { return }
        lastTickSecond = remaining
        switch remaining {
        case 3: Haptics.tick()
        case 2: Haptics.soft()
        case 1: Haptics.thunk()
        default: break
        }
    }

    private func accessibilityValue(remaining: Int) -> String {
        let value = "\(remaining) seconds remaining of \(formatted(totalDuration))"
        guard let nextSetLabel else { return value }
        return "\(value). Next: \(nextSetLabel)"
    }

    private func skipNow() {
        guard !hasEnded else { return }
        hasEnded = true
        onSkip()
    }

    private func extend(by seconds: TimeInterval) {
        guard !hasEnded else { return }
        // Clamp to now so extending from the Go state grants the full
        // 30s instead of counting from the moment the timer hit zero —
        // mirrors WorkoutSession.didExtendRest.
        endTime = max(endTime, Date()).addingTimeInterval(seconds)
        totalDuration += seconds
        hasFiredWarning = false
        hasFinished = false
        onExtend(seconds)
    }

    // MARK: - Math

    private enum DragDirection { case up, down }

    private func hintVisibility(_ offset: CGFloat, direction: DragDirection) -> Double {
        let signed: CGFloat = (direction == .down) ? offset : -offset
        if signed <= 0 { return 0 }
        return min(1, Double(signed / threshold))
    }

    /// Timeline dates land on whole seconds before `endTime`, so Date
    /// arithmetic can yield 5.0000001; rounding that up would skip a second
    /// and its countdown haptic.
    private static func wholeSeconds(_ remaining: TimeInterval) -> Int {
        max(0, Int((remaining - 0.001).rounded(.up)))
    }

    private func formatted(_ seconds: TimeInterval) -> String {
        Duration.seconds(Int(seconds.rounded(.up)))
            .formatted(.time(pattern: .minuteSecond).locale(Locale(identifier: "en_US_POSIX")))
    }
}

/// Shared look for the rest controls: secondary ink with a hairline
/// outline at rest, primary ink while a pull is under way, Volt once the
/// pull would commit.
private struct RestControlChrome: ViewModifier {
    let visibility: Double
    let reduceMotion: Bool

    func body(content: Content) -> some View {
        let committed = visibility >= 1
        return content
            .foregroundStyle(committed ? Tint.inProgress : (visibility > 0 ? Ink.primary : Ink.secondary))
            .background {
                RoundedRectangle(cornerRadius: Radius.chip, style: .continuous)
                    .strokeBorder(committed ? Tint.inProgress : Surface.edgeBright, lineWidth: 1)
            }
            .contentShape(RoundedRectangle(cornerRadius: Radius.chip, style: .continuous))
            .scaleEffect(reduceMotion ? 1.0 : 0.96 + 0.06 * visibility)
    }
}
