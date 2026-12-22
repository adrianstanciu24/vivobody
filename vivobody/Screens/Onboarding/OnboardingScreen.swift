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
//  rest of the app: a left-aligned title, two setup rows, and one way in.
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
        VStack(spacing: Space.xl) {
            GeometryReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: Space.xl) {
                        brand
                        restoreStatus
                        setupSection
                    }
                    .padding(.top, Space.lg)
                    .frame(minHeight: proxy.size.height)
                }
                .scrollBounceBehavior(.basedOnSize, axes: .vertical)
            }
            startButton
                .padding(.bottom, Space.lg)
        }
        .padding(.horizontal, Space.gutter)
        .frame(maxWidth: 580)
        .frame(maxWidth: .infinity)
        .screenBackground()
        .task(prepareFeedback)
        .sheet(isPresented: $isLoggingBodyWeight) {
            BodyWeightLogSheet(target: .create)
        }
    }

    private var brand: some View {
        VStack(spacing: Space.md) {
            Text("VIVOBODY")
                .font(.system(size: 116, weight: .bold))
                .tracking(-2)
                .lineLimit(1)
                .minimumScaleFactor(0.3)

            Color.clear
                .frame(minHeight: dynamicTypeSize.isAccessibilitySize ? 120 : 180, maxHeight: 440)
                .overlay {
                    StarterPrint()
                        .stroke(Tint.primary, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                        .aspectRatio(1, contentMode: .fit)
                        .rotationEffect(.degrees(15))
                }

            HStack {
                Text("EVERY SET,\nLOGGED.")
                Spacer()
                Text("EVERY MUSCLE,\nMAPPED.")
                    .multilineTextAlignment(.trailing)
            }
            .font(.system(.caption, design: .monospaced, weight: .medium))
            .tracking(0.8)
            .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(Ink.studio)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("vivobody. Every set, logged. Every muscle, mapped.")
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
            SettingsHeading(title: "Setup")
            rowLayout {
                rowTitle("Weight unit", subtitle: "Change anytime in Settings.")
                HStack(spacing: Space.xs) {
                    ForEach(WeightUnit.allCases, id: \.self) { unit in
                        unitButton(unit)
                    }
                }
            }
            Divider()
            bodyWeightRow
        }
    }

    private var rowLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Space.sm))
            : AnyLayout(HStackLayout(spacing: Space.md))
    }

    private func unitButton(_ unit: WeightUnit) -> some View {
        let selected = unit == weightUnit
        return Button {
            guard !selected else { return }
            weightUnitRaw = unit.rawValue
            Haptics.selection()
        } label: {
            Text(unit.symbol.uppercased())
                .font(.system(.body, design: .monospaced, weight: .semibold))
                .foregroundStyle(selected ? Surface.instrument : Ink.studio)
                .padding(.horizontal, Space.md)
                .frame(minWidth: 56, minHeight: Space.tapMin)
                .background(selected ? Ink.studio : Surface.instrument,
                            in: RoundedRectangle(cornerRadius: Radius.chip))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(unit.displayName)
        .accessibilityAddTraits(selected ? .isSelected : [])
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
            rowLayout {
                rowTitle("Body weight", subtitle: "Optional. Used to calculate bodyweight exercise load.")
                HStack(spacing: Space.sm) {
                    Text(value ?? "ADD")
                        .font(.system(.body, design: .monospaced, weight: .semibold))
                    Image(systemName: value == nil ? "plus" : "arrow.up.right")
                        .font(.body)
                }
                .foregroundStyle(Tint.primaryText)
                .fixedSize(horizontal: !dynamicTypeSize.isAccessibilitySize, vertical: true)
            }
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
                .font(.body.weight(.medium))
                .foregroundStyle(Ink.primary)
            Text(subtitle)
                .font(.subheadline)
                .foregroundStyle(Ink.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var startButton: some View {
        PrimaryActionButton(
            instrument: true,
            title: "Continue",
            icon: "arrow.right",
            inputLabels: ["Continue", "Start", "Get started"]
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
        // Commit the first frame before warming feedback.
        await Task.yield()
        Haptics.prepare()
    }
}

private nonisolated struct StarterPrint: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: 26, y: 23))
        path.addCurve(to: CGPoint(x: 74, y: 23), control1: CGPoint(x: 37, y: 8), control2: CGPoint(x: 62, y: 8))

        for index in 0 ..< 4 {
            let inset = CGFloat(index) * 6
            let left = 20 + inset
            let right = 80 - inset
            let top = 19 + inset
            path.move(to: CGPoint(x: left - 3, y: 61 + inset))
            path.addCurve(to: CGPoint(x: left, y: 49), control1: CGPoint(x: left, y: 56 + inset), control2: CGPoint(x: left, y: 54))
            path.addCurve(to: CGPoint(x: 50, y: top), control1: CGPoint(x: left, y: 32 + inset), control2: CGPoint(x: 33 + inset * 0.5, y: top))
            path.addCurve(to: CGPoint(x: right, y: 49), control1: CGPoint(x: 67 - inset * 0.5, y: top), control2: CGPoint(x: right, y: 32 + inset))
            path.addCurve(to: CGPoint(x: right - 8, y: 66 + inset), control1: CGPoint(x: right, y: 56 + inset), control2: CGPoint(x: right - 4, y: 62 + inset))
        }
        path.move(to: CGPoint(x: 41, y: 84))
        path.addCurve(to: CGPoint(x: 44, y: 55), control1: CGPoint(x: 44, y: 73), control2: CGPoint(x: 44, y: 64))
        path.addCurve(to: CGPoint(x: 56, y: 55), control1: CGPoint(x: 44, y: 39), control2: CGPoint(x: 56, y: 39))
        path.addCurve(to: CGPoint(x: 47, y: 87), control1: CGPoint(x: 56, y: 69), control2: CGPoint(x: 51, y: 81))
        return path.applying(CGAffineTransform(scaleX: rect.width / 100, y: rect.height / 100))
    }
}

#Preview {
    OnboardingScreen(onStart: {})
        .preferredColorScheme(.dark)
        .modelContainer(for: BodyWeightEntry.self, inMemory: true)
}
