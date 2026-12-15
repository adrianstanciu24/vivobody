//
//  ActiveExerciseIdentitySection.swift
//  vivobody
//
//  The set rail and increment controls emit edits by ID so paging cannot retarget a set.
//

import SwiftUI
import VivoKit

struct ActiveSetIndicatorActions {
    let tapCompleted: (UUID) -> Void
    let edit: (UUID) -> Void
    let markNotDone: (UUID) -> Void
    let delete: (UUID) -> Void
    let remove: (UUID) -> Void
}

struct ActiveExerciseConfigurationActions {
    let addSet: () -> Void
    let removeSet: (UUID) -> Void
    let selectStep: (Double) -> Void
}

struct ActiveExerciseNameSection<MenuContent: View>: View {
    let input: ActiveExerciseIdentityInput
    let position: Int
    let count: Int
    let group: String
    @ScaledMetric(relativeTo: .largeTitle) private var nameSize: CGFloat = 38
    let dynamicTypeSize: DynamicTypeSize
    var density: ActiveExerciseCardDensity = .regular
    let menu: () -> MenuContent

    var body: some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            HStack(spacing: Space.md) {
                Text(String(format: "%02d / %02d", position, count))
                Rectangle().fill(Ink.tertiary).frame(width: 20, height: 1)
                Text(group)
            }
            .instrumentCaption()
            .padding(.bottom, density == .compact ? 0 : Space.sm)
            if let tag = input.supersetTag {
                Text("Superset · \(tag)")
                    .panelLegendType()
                    .foregroundStyle(Tint.primaryText)
                    .accessibilityLabel("Superset, position \(tag)")
            }
            Text(input.name.replacingOccurrences(of: "-", with: "‑"))
                .accessibilityLabel(input.name)
                .font(.system(size: density == .compact ? min(nameSize, 30) : nameSize,
                              weight: .semibold, design: .rounded))
                .tracking(-1.2)
                .foregroundStyle(Ink.training)
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 2)
                .minimumScaleFactor(dynamicTypeSize.isAccessibilitySize ? 0.7 : 0.62)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .contextMenu { menu() }
    }
}

struct ActiveSetStatusSection: View {
    let input: ActiveExerciseIdentityInput
    let actions: ActiveSetIndicatorActions

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            let layout = dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: Space.xs))
                : AnyLayout(HStackLayout(spacing: Space.sm))
            layout {
                if let current = input.sets.first(where: { $0.status == .current }) {
                    let label = "Set \(current.number) of \(input.sets.count)"
                    Text(label.uppercased())
                        .accessibilityLabel(label)
                        .foregroundStyle(Ink.primary)
                        .layoutPriority(1)
                }
                if !dynamicTypeSize.isAccessibilitySize {
                    Spacer(minLength: 0)
                }
                if let last = input.sets.last(where: { $0.status == .completed })?.completedValue {
                    Text("Last \(last)".uppercased())
                        .foregroundStyle(Ink.secondary)
                        .minimumScaleFactor(0.75)
                }
            }
            .font(.system(.caption, design: .monospaced, weight: .medium))
            .tracking(0.8)
            timeline
        }
    }

    private var currentSetID: UUID? {
        input.sets.first(where: { $0.status == .current })?.id
    }

    private var timeline: some View {
        GeometryReader { proxy in
            let count = CGFloat(max(1, input.sets.count))
            let width = max(Space.tapMin, (proxy.size.width + 6) / count - 6)
            ScrollViewReader { reader in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(input.sets) { set in
                            indicator(set)
                                .frame(width: width)
                                .id(set.id)
                        }
                    }
                }
                .scrollBounceBehavior(.basedOnSize)
                .onChange(of: currentSetID, initial: true) { _, current in
                    guard let current else { return }
                    withAnimation(reduceMotion ? nil : .easeOut(duration: 0.3)) {
                        reader.scrollTo(current, anchor: .trailing)
                    }
                }
            }
        }
        .frame(height: Space.tapMin)
    }

    private func segment(_ set: ActiveSetIndicatorInput) -> some View {
        let current = set.status == .current
        return Rectangle()
            .fill(current ? Tint.primary : Ink.secondary.opacity(set.status == .completed ? 1 : 0.27))
            .frame(height: 2)
            .overlay {
                if current {
                    InstrumentLamp(size: 8)
                }
            }
            .frame(maxWidth: .infinity, minHeight: Space.tapMin)
            .contentShape(Rectangle())
    }

    @ViewBuilder
    private func indicator(_ set: ActiveSetIndicatorInput) -> some View {
        switch set.status {
        case .completed:
            completedChip(set)
        case .current, .pending:
            let lamp = segment(set)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Set \(set.number)")
                .accessibilityValue(set.accessibilityValue)
                .accessibilityAddTraits(set.status == .current ? .isSelected : [])
            if set.canRemove {
                lamp
                    .contextMenu {
                        Button(role: .destructive) {
                            actions.remove(set.id)
                        } label: {
                            Label("Remove set", systemImage: "minus.circle")
                        }
                    }
                    .accessibilityAction(named: "Remove set") {
                        actions.remove(set.id)
                    }
            } else {
                lamp
            }
        }
    }

    private func completedChip(_ set: ActiveSetIndicatorInput) -> some View {
        Button {
            actions.tapCompleted(set.id)
        } label: {
            segment(set)
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button {
                actions.edit(set.id)
            } label: {
                Label("Edit set", systemImage: "pencil")
            }
            Button {
                actions.markNotDone(set.id)
            } label: {
                Label("Mark not done", systemImage: "arrow.uturn.backward")
            }
            Button(role: .destructive) {
                actions.delete(set.id)
            } label: {
                Label("Delete set", systemImage: "trash")
            }
        }
        .accessibilityLabel("Set \(set.number)")
        .accessibilityValue(set.accessibilityValue)
        .accessibilityHint("Opens this set for editing")
        .accessibilityAction(named: "Mark not done") { actions.markNotDone(set.id) }
        .accessibilityAction(named: "Delete set") { actions.delete(set.id) }
    }
}

struct ActiveExerciseConfigurationSection: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let input: ActiveExerciseConfigurationInput
    let actions: ActiveExerciseConfigurationActions

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Space.xs))
            : AnyLayout(HStackLayout(spacing: Space.sm))
        layout {
            setCountControls
            if !dynamicTypeSize.isAccessibilitySize {
                Spacer(minLength: 0)
            }
            if let increment = input.stepIncrement {
                stepButton(increment)
            }
        }
    }

    private var setCountControls: some View {
        HStack(spacing: 0) {
            setCountButton("minus", action: removeSetAction)

            Text("\(input.setCount) \(input.setLegend)")
                .instrumentCaption()
                .monospacedDigit()
                .foregroundStyle(Ink.secondary)
                .frame(minWidth: 22)

            setCountButton("plus", action: actions.addSet)
        }
        .fixedSize(horizontal: true, vertical: false)
        // The native Stepper's segments are shorter than 44pt, so it serves
        // only as the accessibility element over the 44pt visual buttons.
        .accessibilityRepresentation {
            Stepper("Sets", value: setCountBinding, in: setCountRange)
                .accessibilityInputLabels([Text("Sets"), Text("Set count")])
        }
    }

    private var setCountBinding: Binding<Int> {
        Binding(
            get: { input.setCount },
            set: { newCount in
                if newCount > input.setCount {
                    actions.addSet()
                } else if newCount < input.setCount {
                    removeSetAction?()
                }
            }
        )
    }

    /// Pins the lower bound to the current count when no set can be removed,
    /// which disables the Stepper's decrement.
    private var setCountRange: ClosedRange<Int> {
        (input.removableSetID == nil ? input.setCount : 0) ... Int.max
    }

    private func setCountButton(_ systemImage: String, action: (() -> Void)?) -> some View {
        Button {
            action?()
        } label: {
            Image(systemName: systemImage)
                .font(Typography.sectionLabel)
                .foregroundStyle(action == nil ? Ink.quaternary : Ink.secondary)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(action == nil)
    }

    private var removeSetAction: (() -> Void)? {
        guard let setID = input.removableSetID else { return nil }
        let removeSet = actions.removeSet
        return { removeSet(setID) }
    }

    private func stepButton(_ increment: ActiveStepIncrementInput) -> some View {
        let setStepperWidth = (Space.tapMin * 2) + 22
        let selection = Binding(
            get: { increment.selected },
            set: { actions.selectStep($0) }
        )
        return Menu {
            Picker(increment.accessibilityLabel, selection: selection) {
                ForEach(increment.options, id: \.self) { option in
                    Text(increment.label(for: option)).tag(option)
                }
            }
            .pickerStyle(.inline)
        } label: {
            HStack(spacing: Space.sm) {
                Text("Step").instrumentCaption()
                Text(increment.label)
                    .font(.system(.footnote, design: .monospaced, weight: .medium))
                Image(systemName: "chevron.down").font(.caption)
            }
            .foregroundStyle(Ink.primary)
            .frame(minWidth: setStepperWidth, minHeight: Space.tapMin)
            .contentShape(Rectangle())
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .accessibilityLabel(increment.accessibilityLabel)
        .accessibilityValue(increment.accessibilityValue)
        .accessibilityHint("Shows the available increments")
    }
}
