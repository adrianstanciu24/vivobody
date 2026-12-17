//
//  Haptics.swift
//  vivobody
//
//  The haptics engine. Every component depends on this.
//
//  Two layers:
//    • UIFeedbackGenerator — sub-frame latency atoms (tick, thunk, slam).
//    • HapticPatternEngine — actor-owned custom patterns (crescendo, breath,
//      swell) that never delay the user action associated with a tap.
//

import UIKit

@MainActor
enum Haptics {
    // MARK: - Cached generators

    private static let lightImpact = UIImpactFeedbackGenerator(style: .light)
    private static let mediumImpact = UIImpactFeedbackGenerator(style: .medium)
    private static let heavyImpact = UIImpactFeedbackGenerator(style: .heavy)
    private static let rigidImpact = UIImpactFeedbackGenerator(style: .rigid)
    private static let softImpact = UIImpactFeedbackGenerator(style: .soft)
    private static let selectionGen = UISelectionFeedbackGenerator()
    private static let notification = UINotificationFeedbackGenerator()

    // MARK: - Custom patterns

    private static let patternEngine = HapticPatternEngine()

    /// Master mute. Reflects the Me-tab Haptics toggle. Read fresh on
    /// every emission so toggling takes effect immediately without
    /// requiring any view to re-publish state. UserDefaults reads are
    /// in-memory after the first hit, so this is effectively free.
    private static var isEnabled: Bool {
        UserDefaults.standard.hapticsEnabled
    }

    // MARK: - Lifecycle

    /// Queue the custom haptic engine for preparation. UIKit's
    /// generators are intentionally prepared only after actual feedback,
    /// when Apple says another nearby interaction can benefit.
    static func prepare() {
        let patternEngine = patternEngine
        Task(priority: .utility) {
            await patternEngine.prepare()
        }
    }

    // MARK: - Atoms

    enum TickTone {
        case standard
        case deep
    }

    /// Light tick — stepper increments, hover transitions.
    static func tick() {
        guard isEnabled else { return }
        lightImpact.impactOccurred(intensity: 0.6)
        lightImpact.prepare()
    }

    static func scrubTick(tone: TickTone = .standard) {
        guard isEnabled else { return }
        rigidImpact.impactOccurred(intensity: tone == .deep ? 0.68 : 0.4)
        rigidImpact.prepare()
    }

    /// Medium thunk — the workhorse. Set complete, primary action.
    static func thunk() {
        guard isEnabled else { return }
        mediumImpact.impactOccurred()
        mediumImpact.prepare()
    }

    /// Heavy slam — PRs, final set. Use sparingly so it stays meaningful.
    static func slam() {
        guard isEnabled else { return }
        heavyImpact.impactOccurred()
        heavyImpact.prepare()
    }

    /// Rigid tap — hard edges (can't decrement below zero, end of list).
    static func rigid() {
        guard isEnabled else { return }
        rigidImpact.impactOccurred()
        rigidImpact.prepare()
    }

    static func soft() {
        guard isEnabled else { return }
        softImpact.impactOccurred()
        softImpact.prepare()
    }

    static func caution() {
        soft()
    }

    /// Selection change — for pickers, segmented controls, wheel rolls.
    static func selection() {
        guard isEnabled else { return }
        selectionGen.selectionChanged()
        selectionGen.prepare()
    }

    static func rir(_ value: Int) {
        guard isEnabled else { return }
        if value == 0 {
            mediumImpact.impactOccurred()
            mediumImpact.prepare()
        } else {
            selectionGen.selectionChanged()
            selectionGen.prepare()
        }
    }

    // MARK: - Notifications

    static func restComplete() {
        if UIApplication.shared.applicationState == .active, UserDefaults.standard.restTimerSoundEnabled {
            Task { await SoundEngine.shared.playRestCue() }
        }
        success()
    }

    static func success() {
        guard isEnabled else { return }
        notification.notificationOccurred(.success)
        notification.prepare()
    }

    // MARK: - Patterns (Core Haptics)

    /// The signature "set complete" feel: three distinct, escalating taps.
    /// Spacing ≥ ~90ms so each is perceived as its own event, not smeared into one.
    /// Sharpness rises alongside intensity, so each tap also feels firmer.
    static func crescendo() {
        guard isEnabled else { return }
        playPattern(.crescendo)
    }

    /// A gentle two-pulse — rest timer warning ("you're almost up").
    static func breath() {
        guard isEnabled else { return }
        playPattern(.breath)
    }

    /// A rising rumble that ends in a slam — finishing a heavy set.
    /// 350ms continuous swell + a transient peak. Total ≈ 400ms.
    ///
    /// `hapticIntensityControl` is a scalar multiplier on the event's
    /// base intensity, so the base must be > 0 for the curve to do anything.
    static func swell() {
        guard isEnabled else { return }
        playPattern(.swell)
    }

    /// The workout-done finale. Reserved for the summary card's Done
    /// button, so finishing a session feels bigger than finishing any
    /// set.
    static func finale() {
        guard isEnabled else { return }
        playPattern(.finale)
    }

    // MARK: - Pattern helpers

    private static func playPattern(_ pattern: HapticPatternKind) {
        let patternEngine = patternEngine
        Task {
            let didPlay = await patternEngine.playIfReady(pattern)
            guard !didPlay, isEnabled else { return }
            mediumImpact.impactOccurred()
            mediumImpact.prepare()
        }
    }
}
