//
//  ActiveExerciseIdentitySection.swift
//  vivobody
//
//  Focused identity, set-timeline, set-count stepper, and step-increment
//  menu for the active exercise instrument. In the timeline a logged set is a
//  glass chip showing its values; the current and pending sets are lamps. It
//  consumes immutable values and emits UUID actions.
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
    let dynamicTypeSize: DynamicTypeSize
    var density: ActiveExerciseCardDensity = .regular
    let menu: () -> MenuContent

    var body: some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            if let tag = input.supersetTag {
                Text("Superset · \(tag)")
                    .panelLegendType()
                    .foregroundStyle(Tint.primaryText)
                    .accessibilityLabel("Superset, position \(tag)")
            }
            Text(input.name)
                .font(Typography.display)
                .foregroundStyle(Ink.primary)
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? 3 : density.nameLineLimit)
                .minimumScaleFactor(dynamicTypeSize.isAccessibilitySize ? 0.7 : density.nameMinimumScaleFactor)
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
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Space.xs))
            : AnyLayout(HStackLayout(spacing: Space.lg))
        layout {
            if let current = input.sets.first(where: { $0.status == .current }) {
                Text("Set \(current.number) of \(input.sets.count)")
                    .font(Typography.sectionLabel)
                    .monospacedDigit()
                    .foregroundStyle(Ink.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .layoutPriority(1)
            }
            timeline
        }
    }

    private static let edgeFade: CGFloat = Space.md

    private var currentSetID: UUID? {
        input.sets.first(where: { $0.status == .current })?.id
    }

    /// Logged-set chips are wide, so a long exercise overflows the row. The
    /// strip then keeps the current set in view instead of the oldest chips.
    private var timeline: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: Space.xs) {
                    ForEach(input.sets) { set in
                        indicator(set)
                            .id(set.id)
                    }
                }
            }
            .contentMargins(.leading, Self.edgeFade, for: .scrollContent)
            .mask {
                HStack(spacing: 0) {
                    LinearGradient(colors: [.clear, .black], startPoint: .leading, endPoint: .trailing)
                        .frame(width: Self.edgeFade)
                    Color.black
                }
            }
            // The fade sits in the gap before the strip, so unscrolled chips
            // keep their place and only a scrolled-off chip fades out.
            .padding(.leading, -Self.edgeFade)
            .frame(maxWidth: .infinity, minHeight: Space.tapMin, alignment: .leading)
            .scrollBounceBehavior(.basedOnSize)
            .onAppear {
                guard let currentSetID else { return }
                proxy.scrollTo(currentSetID, anchor: .trailing)
            }
            .onChange(of: currentSetID) { _, current in
                guard let current else { return }
                withAnimation(reduceMotion ? nil : .easeOut(duration: 0.3)) {
                    proxy.scrollTo(current, anchor: .trailing)
                }
            }
        }
    }

    @ViewBuilder
    private func indicator(_ set: ActiveSetIndicatorInput) -> some View {
        switch set.status {
        case .completed:
            completedChip(set)
        case .current, .pending:
            let lamp = LEDLamp(
                state: set.status == .current ? .armed : .off,
                shape: .segment
            )
            .frame(minWidth: Space.tapMin, minHeight: Space.tapMin)
            .contentShape(Rectangle())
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

    /// A logged set is a control in the same glass as the set stepper, so it
    /// reads as tappable and shows what it will open.
    private func completedChip(_ set: ActiveSetIndicatorInput) -> some View {
        Button {
            actions.tapCompleted(set.id)
        } label: {
            Text(set.completedValue ?? "")
                .font(Typography.sectionLabel)
                .monospacedDigit()
                .lineLimit(1)
                .foregroundStyle(Ink.primary)
                .padding(.horizontal, Space.md)
                .frame(minWidth: Space.tapMin, minHeight: Space.tapMin)
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .coloredGlassControl(cornerRadius: Radius.pill)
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
    let input: ActiveExerciseConfigurationInput
    let actions: ActiveExerciseConfigurationActions

    var body: some View {
        HStack(alignment: .top, spacing: Space.lg) {
            VStack(alignment: .leading, spacing: Space.sm) {
                Text(input.setLegend)
                    .panelLegendType()
                    .foregroundStyle(Ink.secondary)
                    .accessibilityHidden(true)
                setCountControls
            }

            if let increment = input.stepIncrement {
                VStack(alignment: .leading, spacing: Space.sm) {
                    Text("STEP")
                        .panelLegendType()
                        .foregroundStyle(Ink.secondary)
                        .accessibilityHidden(true)
                    stepButton(increment)
                }
            }
        }
    }

    private var setCountControls: some View {
        HStack(spacing: 0) {
            setCountButton("minus", action: removeSetAction)

            Text("\(input.setCount)")
                .font(Typography.metricUnit)
                .monospacedDigit()
                .foregroundStyle(Ink.secondary)
                .frame(minWidth: 22)

            setCountButton("plus", action: actions.addSet)
        }
        .coloredGlassControl(cornerRadius: Radius.pill)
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
            Text(increment.label)
                .font(Typography.metricUnit)
                .monospacedDigit()
                .foregroundStyle(Ink.secondary)
                .padding(.horizontal, Space.md)
                .frame(minWidth: setStepperWidth, minHeight: Space.tapMin)
                .contentShape(Capsule())
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .coloredGlassControl(cornerRadius: Radius.pill)
        .accessibilityLabel(increment.accessibilityLabel)
        .accessibilityValue(increment.accessibilityValue)
        .accessibilityHint("Shows the available increments")
    }
}
