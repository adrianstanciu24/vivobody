//
//  SettingsPreferencesSection.swift
//  vivobody
//

import SwiftUI
import VivoKit

enum SettingsRestNotificationsPresentation: Equatable {
    case available
    case denied
}

struct SettingsHeading: View {
    let title: String

    var body: some View {
        HStack(spacing: Space.xs) {
            Circle().frame(width: 8, height: 8)
            Text(title.uppercased()).font(.subheadline.monospaced())
        }
        .foregroundStyle(Tint.primaryText)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityAddTraits(.isHeader)
    }
}

struct SettingsPreferencesSection: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @Binding var weightUnit: WeightUnit
    @Binding var defaultRestSeconds: Int
    @Binding var hapticsEnabled: Bool
    @Binding var restTimerSoundEnabled: Bool
    @Binding var restNotificationsEnabled: Bool

    let restOptions: [Int]
    let restNotificationsPresentation: SettingsRestNotificationsPresentation

    var body: some View {
        VStack(alignment: .leading, spacing: Space.md) {
            SettingsHeading(title: "Workout")
            weightUnitRow
            VStack(alignment: .leading, spacing: Space.sm) {
                Text("Default rest")
                SegmentedPicker(
                    selection: $defaultRestSeconds,
                    options: restOptions,
                    accessibilityLabel: { "\($0) second rest" },
                    feedback: { _ in },
                    stacksAtAccessibilitySizes: true
                ) { seconds, selected in
                    SegmentedPickerText(text: "\(seconds)s", font: .body.monospaced(), isSelected: selected)
                }
            }
            Divider()
            VStack(spacing: 0) {
                Toggle("Rest timer sound", isOn: $restTimerSoundEnabled)
                    .frame(minHeight: Space.tapMin)
                    .accessibilityHint("Plays a chime when rest ends, including in rest alerts")
                restNotificationsRow
                    .frame(minHeight: Space.tapMin)
                Toggle("Haptics", isOn: $hapticsEnabled)
                    .frame(minHeight: Space.tapMin)
            }
            .tint(Tint.inProgress)
        }
    }

    private var weightUnitRow: some View {
        let stacked = typeSize.isAccessibilitySize
        let layout = stacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Space.sm))
            : AnyLayout(HStackLayout(spacing: Space.sm))
        return layout {
            Text("Weight unit")
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityHint("Changing units does not change logged weights")
            SegmentedPicker(
                selection: $weightUnit,
                options: [.kg, .lb],
                accessibilityLabel: \.displayName,
                feedback: { _ in },
                stacksAtAccessibilitySizes: true
            ) { unit, selected in
                SegmentedPickerText(text: unit.symbol, font: .body.monospaced(), isSelected: selected)
            }
            .frame(maxWidth: stacked ? .infinity : 148)
        }
    }

    @ViewBuilder
    private var restNotificationsRow: some View {
        switch restNotificationsPresentation {
        case .available:
            Toggle("Rest notifications", isOn: $restNotificationsEnabled)
                .accessibilityHint("Notifies you when rest ends in the background")
        case .denied:
            Button {
                restNotificationsEnabled = true
            } label: {
                HStack {
                    Text("Rest notifications")
                    Spacer(minLength: Space.sm)
                    Text("Open Settings ↗").foregroundStyle(Tint.primaryText)
                }
                .frame(minHeight: Space.tapMin)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens iOS Settings to allow notifications")
        }
    }
}
