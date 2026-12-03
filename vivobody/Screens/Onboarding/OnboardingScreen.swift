//
//  OnboardingScreen.swift
//  vivobody
//
//  The one-time first-launch welcome. AppRoot renders it as the window's
//  root until SettingsKey.onboardingCompleted flips true.
//
//  Deliberately NOT a wizard. workout-app-principles.md cuts
//  onboarding wizards, tutorial carousels, and motivational hero copy,
//  so this stays a single calm beat: brand, optional body weight, units,
//  and one way in. Body weight improves bodyweight-exercise load analytics,
//  but an untouched suggestion must never become a recorded measurement.
//  Permissions (Health, notifications) remain contextual.
//
//  The user explicitly opts into body-weight entry before the scrubber is
//  activated. Tapping Continue persists it only in that state, then calls AppRoot,
//  which sets the @AppStorage completion flag and switches to the main app. The
//  unit choice writes straight to SettingsKey.weightUnit; canonical storage
//  remains pounds at the scrubber boundary.
//

import SwiftData
import SwiftUI
import VivoKit

struct OnboardingScreen: View {
    /// Raised when the user taps Continue. AppRoot owns the
    /// onboarding-completed flag and transition to the main app.
    let onStart: () -> Void

    @Environment(\.modelContext) private var context

    @Query
    private var bodyWeightEntries: [BodyWeightEntry]

    init(onStart: @escaping () -> Void) {
        self.onStart = onStart
        var latestBodyweight = FetchDescriptor<BodyWeightEntry>(
            sortBy: [SortDescriptor(\.date, order: .reverse)]
        )
        latestBodyweight.fetchLimit = 1
        _bodyWeightEntries = Query(latestBodyweight)
    }

    @AppStorage(SettingsKey.weightUnit)
    private var weightUnitRaw: String = SettingsDefaults.weightUnit

    private var weightUnit: WeightUnit {
        WeightUnit(rawValue: weightUnitRaw) ?? .lb
    }

    /// Canonical pounds. The scrubber converts at its UI boundary.
    @State private var bodyWeight: Double = 180
    @State private var includesBodyWeight = false
    /// Display-unit increment, local to this one-time setup surface.
    @State private var bodyWeightStep: Double = WeightUnit.lb.bodyWeightStep
    @State private var isSaving = false
    @State private var saveError: SaveErrorBox? = nil

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(CloudSyncMonitor.self) private var cloudSync: CloudSyncMonitor?

    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            ScrollView {
                accessibilityLayout
            }
            .scrollBounceBehavior(.basedOnSize, axes: .vertical)
            .scrollIndicators(.hidden)
            .screenBackground()
            .onAppear(perform: hydrate)
            .task(prepareFeedback)
            .saveErrorAlert($saveError)
        } else {
            standardLayout
                .screenBackground()
                .onAppear(perform: hydrate)
                .task(prepareFeedback)
                .saveErrorAlert($saveError)
        }
    }

    private var standardLayout: some View {
        VStack(spacing: 0) {
            // Deliberately top-anchored: the brand opens the screen and
            // leaves the centre to the one piece of personal setup.
            brand
                .padding(.top, Space.section)

            restoreStatus
                .padding(.top, Space.lg)

            Spacer(minLength: Space.md)

            VStack(spacing: Space.section + Space.xl) {
                bodyWeightPicker
                unitPicker
            }
            .frame(maxWidth: 360)

            Spacer(minLength: Space.xl)

            onboardingActions
        }
        .padding(.horizontal, Space.gutter)
        .padding(.bottom, Space.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    /// Accessibility categories trade the fixed, spacer-driven stage
    /// for a single continuous scroll so every label and control can
    /// grow at its requested size without clipping the Start action.
    private var accessibilityLayout: some View {
        VStack(spacing: Space.section) {
            brand

            restoreStatus

            VStack(spacing: Space.section) {
                bodyWeightPicker
                unitPicker
            }
            .frame(maxWidth: 360)

            onboardingActions
        }
        .padding(.horizontal, Space.gutter)
        .padding(.vertical, Space.section)
        .frame(maxWidth: .infinity)
    }

    // MARK: - Logo

    private var logo: some View {
        Image("LogoMark")
            .renderingMode(.template)
            .resizable()
            .scaledToFit()
            .frame(width: 88, height: 88)
            .foregroundStyle(Tint.primary)
            .accessibilityHidden(true)
    }

    // MARK: - Wordmark

    private static let descriptor = "A simple workout log that keeps your training on this phone."

    private var brand: some View {
        VStack(spacing: Space.md) {
            logo

            VStack(spacing: Space.sm) {
                Text("vivobody")
                    .font(Typography.display)
                    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                    .foregroundStyle(Ink.primary)

                Text(Self.descriptor)
                    .font(Typography.body)
                    .foregroundStyle(Ink.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: 300)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("vivobody. \(Self.descriptor)")
        .accessibilityIdentifier("onboardingBrand")
    }

    // MARK: - iCloud restore

    /// A returning user's history and settings can land while they read this
    /// screen; the readout says so instead of leaving it looking brand new.
    @ViewBuilder
    private var restoreStatus: some View {
        let restore = cloudSync?.restore ?? .inactive
        Group {
            if restore.isVisible {
                CloudRestoreStatus(phase: restore)
                    .transition(.opacity.combined(with: .scale(scale: 0.94)))
            }
        }
        .animation(.spring(response: 0.45, dampingFraction: 0.88), value: restore.isVisible)
    }

    // MARK: - Body weight

    private var bodyWeightPicker: some View {
        VStack(spacing: Space.md) {
            Text("Body weight · Optional")
                .panelLegend()

            ZStack {
                VStack(spacing: Space.md) {
                    WeightScrubber(
                        canonicalWeight: $bodyWeight,
                        purpose: .body,
                        displayStep: bodyWeightStep,
                        label: nil,
                        pointsPerStep: 8,
                        valueFontSize: 88,
                        presentation: .bare,
                        showsScrubHint: includesBodyWeight,
                        performsScrubNudge: includesBodyWeight,
                        keepsRailVisible: true,
                        centersValue: true
                    )

                    bodyWeightStepControl
                }
                .modifier(OnboardingStateVisibility(isVisible: includesBodyWeight))

                bodyWeightEmptyState
                    .modifier(OnboardingStateVisibility(isVisible: !includesBodyWeight))
            }
        }
        .accessibilityElement(children: .contain)
    }

    private var bodyWeightEmptyState: some View {
        VStack(spacing: Space.sm) {
            Text("Not added")
                .font(Typography.metricLg)
                .foregroundStyle(Ink.primary)

            Text("Helps calculate bodyweight exercise load. You can add it later in the Me screen.")
                .font(Typography.caption)
                .foregroundStyle(Ink.tertiary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: 280)

            Button {
                includesBodyWeight = true
                Haptics.selection()
            } label: {
                Label("Add body weight", systemImage: "plus")
                    .font(Typography.headline)
                    .foregroundStyle(Ink.primary)
                    .padding(.horizontal, Space.lg)
                    .frame(minHeight: Space.tapMin)
            }
            .buttonStyle(.plain)
            .coloredGlassControl(cornerRadius: Radius.pill)
            .padding(.top, Space.lg)
            .accessibilityIdentifier("onboardingAddBodyWeightButton")
            .accessibilityHint("Shows an adjustable body weight")
        }
    }

    private var bodyWeightStepControl: some View {
        bodyWeightStepButton
            .frame(maxWidth: .infinity, alignment: .center)
    }

    /// The compact cycling increment control from Active Workout, tuned
    /// to scale precision instead of plate jumps.
    private var bodyWeightStepButton: some View {
        let options = weightUnit.bodyWeightStepOptions
        let label = WeightUnit.stepLabel(bodyWeightStep, unit: weightUnit.symbol)
        return Button {
            let index = options.firstIndex(of: bodyWeightStep) ?? 0
            let next = options[(index + 1) % options.count]
            Haptics.selection()
            bodyWeightStep = next
            snapBodyWeight(to: next, unit: weightUnit)
        } label: {
            Text(label)
                .font(Typography.metricUnit)
                .monospacedDigit()
                .foregroundStyle(Ink.secondary)
                .padding(.horizontal, Space.lg)
                .frame(minHeight: Space.tapMin)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .coloredGlassControl(cornerRadius: Radius.pill)
        .accessibilityLabel("Body weight increment")
        .accessibilityValue(label)
    }

    // MARK: - Unit picker

    private var unitPicker: some View {
        VStack(spacing: Space.lg) {
            Text("Which units do you lift in?")
                .font(Typography.caption)
                .foregroundStyle(Ink.tertiary)

            SegmentedPicker(
                selection: unitSelection,
                options: WeightUnit.allCases,
                accessibilityLabel: \.displayName,
                stacksAtAccessibilitySizes: true,
                minSegmentHeight: Space.rowMin
            ) { unit, _ in
                HStack(spacing: Space.xs) {
                    Text(unit.symbol)
                        .font(Typography.metricInline)
                    Text(unit.displayName)
                        .font(Typography.micro)
                        .opacity(Opacity.emphasis)
                }
            }
            .frame(maxWidth: dynamicTypeSize.isAccessibilitySize ? 360 : 260)
        }
    }

    /// Changing units also resets the body-weight increment and snaps the
    /// value to it, so the scrubber never shows an off-grid number.
    private var unitSelection: Binding<WeightUnit> {
        Binding(
            get: { weightUnit },
            set: { unit in
                weightUnitRaw = unit.rawValue
                bodyWeightStep = unit.bodyWeightStep
                snapBodyWeight(to: unit.bodyWeightStep, unit: unit)
            }
        )
    }

    // MARK: - Start

    private var onboardingActions: some View {
        VStack(spacing: Space.md) {
            Button {
                includesBodyWeight = false
                Haptics.selection()
            } label: {
                Text("Remove body weight")
                    .font(Typography.headline)
                    .foregroundStyle(Ink.secondary)
                    .frame(maxWidth: .infinity, minHeight: Space.tapMin)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .coloredGlassControl(cornerRadius: Radius.chip)
            .accessibilityIdentifier("onboardingNotNowButton")
            .accessibilityHint("Hides body weight so it is not recorded")
            .modifier(OnboardingStateVisibility(isVisible: includesBodyWeight))

            startButton
        }
    }

    private var startButton: some View {
        // No extra softElevation: the prominent glass button draws its
        // own depth, and this static screen has no scrolling content
        // the CTA needs to lift off of.
        PrimaryActionButton(
            title: "Continue",
            icon: "arrow.right",
            inputLabels: ["Continue", "Start", "Get started"],
            sound: .finale
        ) {
            saveAndStart()
        }
        .accessibilityIdentifier("onboardingStartButton")
        .disabled(isSaving)
        .opacity(isSaving ? Opacity.medium : 1)
        .accessibilityHint(
            includesBodyWeight
                ? "Records body weight and opens the app"
                : "Opens the app without recording body weight"
        )
    }

    // MARK: - Setup state

    private func hydrate() {
        if let latest = bodyWeightEntries.first {
            bodyWeight = latest.weight
            includesBodyWeight = true
        }
        bodyWeightStep = weightUnit.bodyWeightStep
        snapBodyWeight(to: bodyWeightStep, unit: weightUnit)
    }

    private func prepareFeedback() async {
        // Commit the first frame before warming feedback. Audio buffers decode
        // on a utility task, so preparation cannot hold up either toggle.
        await Task.yield()
        Haptics.prepare()
    }

    private func snapBodyWeight(to step: Double, unit: WeightUnit) {
        let displayed = WeightFormatter.toDisplay(bodyWeight, unit: unit)
        let snapped = (displayed / step).rounded() * step
        bodyWeight = WeightFormatter.toCanonical(snapped, unit: unit)
    }

    private func saveAndStart() {
        guard !isSaving, !includesBodyWeight || (bodyWeight.isFinite && bodyWeight > 0) else { return }
        isSaving = true
        weightUnitRaw = weightUnit.rawValue

        guard includesBodyWeight else {
            onStart()
            return
        }

        let now = Date()
        if let existing = bodyWeightEntries.entry(on: now) {
            existing.date = now
            existing.weight = bodyWeight
        } else {
            context.insert(BodyWeightEntry(date: now, weight: bodyWeight))
        }

        do {
            try context.saveOrRollback()
            WidgetSnapshotWriter.writeAll(in: context)
            onStart()
        } catch {
            saveError = SaveErrorBox(error, situation: .setup)
            isSaving = false
        }
    }
}

/// Keeps both onboarding states in the render tree from the first frame.
/// Toggling body-weight entry then changes only presentation and interaction;
/// it does not synchronously construct and compile a new glass-heavy subtree.
private struct OnboardingStateVisibility: ViewModifier {
    let isVisible: Bool

    func body(content: Content) -> some View {
        content
            .opacity(isVisible ? 1 : 0)
            .allowsHitTesting(isVisible)
            .accessibilityHidden(!isVisible)
            .disabled(!isVisible)
    }
}

#Preview {
    OnboardingScreen(onStart: {})
        .preferredColorScheme(.dark)
        .modelContainer(for: BodyWeightEntry.self, inMemory: true)
}
