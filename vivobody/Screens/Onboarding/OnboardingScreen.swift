//
//  OnboardingScreen.swift
//  vivobody
//
//  The one-time first-launch welcome. AppRoot renders it as the window's
//  root until SettingsKey.onboardingCompleted flips true.
//
//  Deliberately NOT a wizard. workout-app-principles.md cuts
//  onboarding wizards, tutorial carousels, and motivational hero copy,
//  so this stays a single calm beat built from the same parts as the
//  rest of the app: a left-aligned title, one setup card, and one way in.
//  Permissions (Health, notifications) remain contextual.
//
//  The unit row writes straight to SettingsKey.weightUnit. The body-weight
//  row opens the same BodyWeightLogSheet the Me tab uses, so a value is
//  recorded only when the user saves it there; an untouched suggestion
//  never becomes a measurement. Continue only pins the unit and calls
//  AppRoot, which sets the completion flag and switches to the main app.
//

import SwiftData
import SwiftUI
import VivoKit

struct OnboardingScreen: View {
    /// Raised when the user taps Continue. AppRoot owns the
    /// onboarding-completed flag and transition to the main app.
    let onStart: () -> Void

    /// The latest entry, so a value saved from the sheet or restored from
    /// iCloud shows in the row.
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

    @State private var isLoggingBodyWeight = false

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(CloudSyncMonitor.self) private var cloudSync: CloudSyncMonitor?

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                ScrollView {
                    accessibilityLayout
                }
                .scrollBounceBehavior(.basedOnSize, axes: .vertical)
                .scrollIndicators(.hidden)
            } else {
                standardLayout
            }
        }
        .screenBackground()
        .task(prepareFeedback)
        .sheet(isPresented: $isLoggingBodyWeight) {
            BodyWeightLogSheet(target: .create)
        }
    }

    /// The brand sits where every tab's large title sits; the setup card
    /// and Continue stay together at the bottom, within thumb reach.
    private var standardLayout: some View {
        VStack(alignment: .leading, spacing: 0) {
            brand
                .padding(.top, Space.section)

            restoreStatus
                .padding(.top, Space.xl)

            Spacer(minLength: Space.section)

            setupSection

            startButton
                .padding(.top, Space.xl)
        }
        .padding(.horizontal, Space.gutter)
        .padding(.bottom, Space.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    /// Accessibility categories trade the fixed, spacer-driven stage
    /// for a single continuous scroll so every label and control can
    /// grow at its requested size without clipping the Continue action.
    private var accessibilityLayout: some View {
        VStack(alignment: .leading, spacing: Space.section) {
            brand
            restoreStatus
            setupSection
            startButton
        }
        .padding(.horizontal, Space.gutter)
        .padding(.vertical, Space.section)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Brand

    private static let descriptor = "Every set, logged. Every muscle, mapped."

    private var brand: some View {
        VStack(alignment: .leading, spacing: Space.lg) {
            Image("LogoMark")
                .renderingMode(.template)
                .resizable()
                .scaledToFit()
                .frame(width: 52, height: 52)
                .foregroundStyle(Tint.primary)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: Space.xs) {
                Text("vivobody")
                    .font(Typography.display)
                    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                    .foregroundStyle(Ink.primary)

                Text(Self.descriptor)
                    .font(Typography.body)
                    .foregroundStyle(Ink.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("vivobody. \(Self.descriptor)")
        .accessibilityAddTraits(.isHeader)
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
                    .transition(.opacity.combined(with: .scale(scale: 0.94, anchor: .leading)))
            }
        }
        .animation(.spring(response: 0.45, dampingFraction: 0.88), value: restore.isVisible)
    }

    // MARK: - Setup

    private var setupSection: some View {
        VStack(alignment: .leading, spacing: Space.md) {
            SectionHeader(title: "Setup")

            VStack(alignment: .leading, spacing: 0) {
                unitRow
                rowDivider
                bodyWeightRow
            }
            .contentCard()
        }
    }

    private var unitRow: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Space.md) {
                rowTitle("Weight Unit", subtitle: "You can change it in Settings")
                Spacer(minLength: Space.sm)
                unitPicker
                    .frame(width: 128)
            }

            VStack(alignment: .leading, spacing: Space.md) {
                rowTitle("Weight Unit", subtitle: "You can change it in Settings")
                unitPicker
            }
        }
        .padding(.horizontal, Space.lg)
        .padding(.vertical, Space.md)
        .frame(minHeight: Space.rowMin)
    }

    private var unitPicker: some View {
        SegmentedPicker(
            selection: unitSelection,
            options: WeightUnit.allCases,
            accessibilityLabel: \.displayName,
            stacksAtAccessibilitySizes: true
        ) { unit, isSelected in
            SegmentedPickerText(text: unit.symbol, font: Typography.metricInline, isSelected: isSelected)
        }
    }

    private var unitSelection: Binding<WeightUnit> {
        Binding(
            get: { weightUnit },
            set: { weightUnitRaw = $0.rawValue }
        )
    }

    private var bodyWeightRow: some View {
        let latest = bodyWeightEntries.first
        let value = latest.map {
            WeightFormatter.string($0.weight, unit: weightUnit, fractionDigits: 1)
        }
        return Button {
            Haptics.selection()
            isLoggingBodyWeight = true
        } label: {
            HStack(spacing: Space.md) {
                rowTitle("Body Weight", subtitle: "Optional. Used for bodyweight exercise load")
                Spacer(minLength: Space.sm)
                Text(value ?? "Add")
                    .font(value == nil ? Typography.sectionLabel : Typography.metricInline)
                    .monospacedDigit()
                    .foregroundStyle(value == nil ? Tint.primaryText : Ink.primary)
                    .fixedSize()
                Image(systemName: "chevron.right")
                    .font(Typography.caption)
                    .foregroundStyle(Ink.tertiary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, Space.lg)
            .padding(.vertical, Space.md)
            .frame(maxWidth: .infinity, minHeight: Space.rowMin, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Body weight")
        .accessibilityValue(value ?? "Not added")
        .accessibilityHint("Optional. Opens the body weight log")
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("onboardingBodyWeightRow")
    }

    private func rowTitle(_ title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            Text(title)
                .font(Typography.sectionHeading)
                .foregroundStyle(Ink.primary)
            Text(subtitle)
                .font(Typography.caption)
                .foregroundStyle(Ink.tertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var rowDivider: some View {
        Rectangle()
            .fill(Surface.edge)
            .frame(height: 0.5)
            .padding(.horizontal, Space.lg)
            .accessibilityHidden(true)
    }

    // MARK: - Start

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
            // Pins the region-derived default so a later locale change
            // cannot silently switch the unit of an existing install.
            weightUnitRaw = weightUnit.rawValue
            onStart()
        }
        .accessibilityIdentifier("onboardingStartButton")
        .accessibilityHint("Opens the app")
    }

    private func prepareFeedback() async {
        // Commit the first frame before warming feedback. Audio buffers decode
        // on a utility task, so preparation cannot hold up the first tap.
        await Task.yield()
        Haptics.prepare()
    }
}

#Preview {
    OnboardingScreen(onStart: {})
        .preferredColorScheme(.dark)
        .modelContainer(for: BodyWeightEntry.self, inMemory: true)
}
