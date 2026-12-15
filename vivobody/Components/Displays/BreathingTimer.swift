//
//  BreathingTimer.swift
//  vivobody
//
//  Rest gestures and warnings follow the session deadline, independent of animation frames.
//

import SwiftUI
import UIKit
import VivoKit

struct BreathingTimer: View {
    let duration: TimeInterval
    var nextSetLabel: String? = nil
    var nextPosition: String?
    var prescription: String?
    var onMinimize: (() -> Void)?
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
        nextPosition: String? = nil,
        prescription: String? = nil,
        onMinimize: (() -> Void)? = nil,
        onComplete: @escaping () -> Void = {},
        onSkip: @escaping () -> Void = {},
        onExtend: @escaping (TimeInterval) -> Void = { _ in }
    ) {
        self.duration = duration
        self.nextSetLabel = nextSetLabel
        self.nextPosition = nextPosition
        self.prescription = prescription
        self.onMinimize = onMinimize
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
        VStack(spacing: 0) {
            HStack(spacing: Space.sm) {
                InstrumentLamp()
                Text(hasFinished ? "Go" : "Rest")
                    .instrumentCaption()
            }
            .frame(maxWidth: .infinity, minHeight: Space.tapMin)
            .accessibilityHidden(true)
            .overlay(alignment: .leading) {
                if let onMinimize {
                    Button(action: onMinimize) {
                        Image(systemName: "chevron.down")
                            .frame(width: Space.tapMin, height: Space.tapMin)
                            .background(.thinMaterial, in: Circle())
                    }
                    .foregroundStyle(Ink.secondary)
                    .accessibilityLabel("Minimize workout")
                    .padding(.leading, Space.gutter)
                }
            }
            .padding(.top, Space.sm)

            readout(progress: progress, remaining: remaining)
                .frame(minHeight: 144)
            if let nextSetLabel {
                ViewThatFits(in: .vertical) {
                    nextLine(nextSetLabel).fixedSize(horizontal: false, vertical: true)
                    ScrollView { nextLine(nextSetLabel) }
                }
                .padding(.horizontal, Space.gutter)
                .accessibilityHidden(prescription == nil)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(prescription ?? "")
            }
            controls
                .padding(.horizontal, Space.gutter)
                .padding(.bottom, Space.sm)
        }
        .background(Surface.instrument.ignoresSafeArea())
        .contentShape(Rectangle())
        .gesture(skipOrExtendGesture)
        .accessibilityElement(children: .contain)
    }

    private func readout(progress: Double, remaining: TimeInterval) -> some View {
        GeometryReader { proxy in
            let side = min(proxy.size.width, proxy.size.height)
            let seconds = Self.wholeSeconds(remaining)
            ZStack {
                RestResonance(remaining: 1 - progress, finalSeconds: seconds <= 10,
                              pull: dragOffset, impulse: lastExtension)
                VStack(spacing: min(14, side * 0.035)) {
                    Text(formatted(Double(seconds)))
                        .font(.system(size: min(96, side * 0.206), weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .tracking(-side * 0.008)
                        .lineLimit(1)
                        .minimumScaleFactor(0.35)
                        .frame(width: side * 0.45)
                        .foregroundStyle(seconds <= 10 ? Tint.primaryText : Ink.training)
                        .animation(reduceMotion ? nil : .easeOut(duration: 0.32), value: seconds <= 10)
                    Text("Of \(formatted(totalDuration))")
                        .instrumentCaption()
                        .lineLimit(1)
                        .minimumScaleFactor(0.55)
                        .frame(maxWidth: side * 0.4)
                }
            }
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

    @ScaledMetric(relativeTo: .title2) private var nextSize: CGFloat = 27
    @State private var lastExtension: Date?

    private func nextLine(_ name: String) -> some View {
        VStack(alignment: .leading, spacing: Space.sm) {
            Divider().padding(.bottom, Space.sm)
            HStack {
                Text("Up next")
                    .foregroundStyle(Tint.primaryText)
                Spacer()
                if let nextPosition {
                    Text(nextPosition)
                }
            }
            .instrumentCaption()
            .padding(.bottom, Space.sm)
            Text(name)
                .font(.system(size: nextSize, weight: .semibold, design: .rounded))
                .tracking(-0.65)
                .foregroundStyle(Ink.primary)
                .fixedSize(horizontal: false, vertical: true)
            if let prescription {
                Text(prescription)
                    .foregroundStyle(Ink.secondary)
            }
        }
        .padding(.bottom, dynamicTypeSize.isAccessibilitySize ? Space.lg : 48)
    }

    private var controls: some View {
        HStack(spacing: Space.md) {
            Button(action: extendWithFeedback) {
                Label("30 sec", systemImage: "plus")
                    .padding(.horizontal, Space.xl)
                    .frame(minWidth: 132, minHeight: Space.actionMin)
                    .contentShape(Rectangle())
                    .overlay { RoundedRectangle(cornerRadius: Radius.chip).strokeBorder(pastExtendThreshold ? Tint.primary : Ink.tertiary.opacity(0.4)) }
            }
            .accessibilityLabel("Add 30 seconds")
            .accessibilityIdentifier("restExtendButton")

            Button(action: skipWithFeedback) {
                HStack {
                    Text(skipAccessibilityLabel)
                    Image(systemName: "arrow.right")
                }
                .frame(maxWidth: .infinity, minHeight: Space.actionMin)
                .foregroundStyle(Surface.instrument)
                .background(pastSkipThreshold ? Tint.primaryText : Ink.training, in: RoundedRectangle(cornerRadius: Radius.chip))
            }
            .accessibilityLabel(skipAccessibilityLabel)
            .accessibilityIdentifier("restSkipButton")
        }
        .buttonStyle(.plain)
        .foregroundStyle(Ink.primary)
        .font(.system(.body, weight: .medium))
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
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
                if !down {
                    pastSkipThreshold = false
                }
                if up, !pastExtendThreshold {
                    pastExtendThreshold = true
                    Haptics.selection(playsSound: false)
                }
                if !up {
                    pastExtendThreshold = false
                }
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
        if mag <= threshold {
            return raw
        }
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
        if remaining == lastTickSecond {
            return
        }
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
        let prefix = nextPosition.map { "\($0) · " } ?? ""
        return "\(value). Next: \(prefix)\(nextSetLabel)"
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
        lastExtension = .now
        hasFiredWarning = false
        hasFinished = false
        onExtend(seconds)
    }

    // MARK: - Math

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
