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
    let selectStep: @MainActor @Sendable (Double) -> Void
}

struct ActiveExerciseNameSection<MenuContent: View>: View {
    let input: ActiveExerciseIdentityInput
    @Binding var page: Int
    let usesPageCounter: Bool
    let position: Int
    let count: Int
    let group: String
    @ScaledMetric(relativeTo: .largeTitle) private var nameSize: CGFloat = 49
    let dynamicTypeSize: DynamicTypeSize
    var density: ActiveExerciseCardDensity = .regular
    let menu: () -> MenuContent

    var body: some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            HStack(spacing: Space.md) {
                Text(String(format: "%02d / %02d", position, count))
                    .textCase(nil)
                    .accessibilityRepresentation {
                        if usesPageCounter {
                            PageDots(count: count + 1, selection: $page)
                                .textCase(nil)
                        } else {
                            Text("Exercise \(position) of \(count)")
                        }
                    }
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
                .font(.system(size: density == .compact ? min(nameSize, 36) : nameSize,
                              weight: .heavy, design: .rounded))
                .tracking(-1.9)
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
    let compact: Bool
    let settings: ActiveExerciseConfigurationSection
    let input: ActiveExerciseIdentityInput
    let actions: ActiveSetIndicatorActions

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var showingSettings = false

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 0 : Space.xs) {
            if let current = input.sets.first(where: { $0.status == .current }) {
                let label = "Set \(current.number) of \(input.sets.count)"
                if compact {
                    let layout = dynamicTypeSize.isAccessibilitySize
                        ? AnyLayout(VStackLayout(alignment: .leading, spacing: Space.xs))
                        : AnyLayout(HStackLayout(spacing: Space.sm))
                    layout {
                        optionsButton(number: current.number, label: label)
                        if !dynamicTypeSize.isAccessibilitySize {
                            Spacer(minLength: 0)
                        }
                        settings.quickSetControls
                    }
                } else {
                    Text(label.uppercased())
                        .font(.system(.caption, design: .monospaced, weight: .bold))
                        .accessibilityLabel(label)
                }
            }
            timeline
        }
    }

    private func optionsButton(number: Int, label: String) -> some View {
        Button {
            showingSettings = true
        } label: {
            HStack(spacing: Space.sm) {
                Text(String(format: "SET %02d / %02d", number, input.sets.count))
                    .font(.system(.subheadline, design: .monospaced, weight: .bold))
                Image(systemName: "chevron.down")
                    .font(.caption.bold())
            }
            .foregroundStyle(Ink.primary)
            .frame(minHeight: Space.tapMin)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityLabel(label)
        .accessibilityHint("Manage sets and increments")
        .accessibilityIdentifier("activeSetOptionsButton")
        .popover(isPresented: $showingSettings) {
            VStack(alignment: .leading, spacing: Space.md) {
                HStack {
                    Text("Set options").font(Typography.headline)
                    Spacer()
                    Button("Done") { showingSettings = false }
                        .frame(minHeight: Space.tapMin)
                }
                if let last = input.sets.last(where: { $0.status == .completed })?.completedValue {
                    Text("Last \(last)").foregroundStyle(Ink.secondary)
                }
                settings
            }
            .padding(Space.lg)
            .presentationCompactAdaptation(.popover)
        }
    }

    private var currentSetID: UUID? {
        input.sets.first(where: { $0.status == .current })?.id
    }

    private var timeline: some View {
        GeometryReader { proxy in
            let count = CGFloat(max(1, input.sets.count))
            let width = max(Space.tapMin, proxy.size.width / count)
            ScrollViewReader { reader in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 0) {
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
        return RoundedRectangle(cornerRadius: 2, style: .continuous)
            .fill(current ? Tint.primary : set.status == .completed ? Ink.primary : Ink.tertiary.opacity(0.45))
            .frame(height: 8)
            .padding(.horizontal, 3)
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
            stepMenu
        }
    }

    var stepMenu: ActiveStepMenu? {
        input.stepIncrement.map { ActiveStepMenu(increment: $0, select: actions.selectStep) }
    }

    var quickSetControls: some View {
        HStack(spacing: Space.sm) {
            setCountButton("minus", action: removeSetAction)
                .background(Ink.primary.opacity(0.10), in: Circle())
                .accessibilityLabel("Remove set")
            setCountButton("plus", action: actions.addSet)
                .background(Ink.primary.opacity(0.10), in: Circle())
                .accessibilityLabel("Add set")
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
                .frame(width: Space.tapMin, height: Space.tapMin)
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
}

struct ActiveStepMenu: View {
    let increment: ActiveStepIncrementInput
    let select: @MainActor @Sendable (Double) -> Void

    var body: some View {
        let selection = Binding(
            get: { increment.selected },
            set: select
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
                Text("Step").foregroundStyle(Ink.secondary)
                Text("·").foregroundStyle(Ink.secondary).accessibilityHidden(true)
                Text(increment.label)
                    .font(.system(.footnote, design: .monospaced, weight: .medium))
                Image(systemName: "chevron.down").font(.caption)
            }
            .font(.footnote.weight(.medium))
            .foregroundStyle(Ink.primary)
            .padding(.horizontal, Space.md)
            .padding(.vertical, Space.sm)
            .background(Ink.primary.opacity(0.10), in: Capsule())
            .frame(minHeight: Space.tapMin)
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
