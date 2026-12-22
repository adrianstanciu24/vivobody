//
//  ExerciseComparisonScreen.swift
//  vivobody
//
//  Visual, instrument-first exercise comparison reached from Exercise
//  Detail. A persistent A/B identity key and three-mode selector keep the
//  screen navigable; each mode shows one focused comparison instead of a
//  long document. All conclusions remain catalog-authored and descriptive.
//

import SwiftUI
import VivoKit

enum ExerciseComparisonPanel: String, CaseIterable, Hashable {
    case muscles
    case movement
    case tracking

    var title: String {
        switch self {
        case .muscles: "Muscles"
        case .movement: "Movement"
        case .tracking: "Tracking"
        }
    }
}

struct ExerciseComparisonScreen: View {
    let anchor: ExerciseCatalogItem
    let other: ExerciseCatalogItem

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss

    @State var selectedPanel: ExerciseComparisonPanel = .muscles
    @State var muscleScope: ExerciseComparison.AnatomyScope = .trainingVolume
    @State var showsDirectionExplanation = false
    @State var showsTrackingExplanation = false

    /// Shared by the focused panels in the companion source files.
    var comparison: ExerciseComparison {
        ExerciseComparison(anchor: anchor, other: other)
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.vertical) {
                VStack(alignment: .leading, spacing: 0) {
                    Color.clear
                        .frame(height: 1)
                        .id("comparison-panel-top")

                    selectedPanelContent
                        .id(selectedPanel)
                }
                .padding(.top, Space.lg)
                .padding(.bottom, Space.section)
                .frame(maxWidth: .infinity, alignment: .leading)
                .containerRelativeFrame(.horizontal)
            }
            .contentMargins(.horizontal, Space.gutter, for: .scrollContent)
            .scrollBounceBehavior(.basedOnSize, axes: .vertical)
            .scrollEdgeEffectStyle(.soft, for: .bottom)
            .onChange(of: selectedPanel) { _, _ in
                scrollToPanelTop(proxy)
            }
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            comparisonControlDeck
        }
        .screenBackground()
        .navigationTitle("Compare")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Done") { dismiss() }
                    .accessibilityIdentifier("comparison-done")
            }
        }
    }

    @ViewBuilder
    private var selectedPanelContent: some View {
        switch selectedPanel {
        case .muscles:
            musclesPanel
        case .movement:
            movementPanel
        case .tracking:
            trackingPanel
        }
    }

    // MARK: - Persistent controls

    private var comparisonControlDeck: some View {
        VStack(spacing: 0) {
            HStack(alignment: .top, spacing: 2) {
                identityItem(label: "A", name: anchor.name)
                identityItem(label: "B", name: other.name)
            }
            .background {
                HStack(spacing: 2) {
                    comparisonControlFillColor(.accent)
                    comparisonControlFillColor(.compare)
                }
                PrintGrain()
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Comparing \(anchor.name) with \(other.name)")

            HStack(spacing: 0) {
                ForEach(ExerciseComparisonPanel.allCases, id: \.self) { panel in
                    choiceButton(label: panel.title, selected: selectedPanel == panel, tab: true) {
                        selectedPanel = panel
                    }
                    .accessibilityIdentifier("comparison-panel-\(panel.rawValue)")
                }
            }
        }
        .background(Surface.background)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }

    private func identityItem(label: String, name: String) -> some View {
        VStack(alignment: .leading, spacing: Space.sm) {
            HStack(spacing: Space.sm) {
                Text(label)
                    .font(Typography.metricInline.bold())
                Rectangle().frame(height: 1)
                Image(systemName: "plus").font(.caption2)
            }
            .accessibilityHidden(true)
            Text(name)
                .font(.system(.title2, weight: .bold))
                .tracking(-0.7)
                .lineLimit(3)
                .minimumScaleFactor(0.7)
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(.black)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, Space.lg)
        .padding(.vertical, Space.md)
    }

    func choiceButton(
        label: String,
        selected: Bool,
        tint: Color = Ink.studio,
        tab: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            guard !selected else { return }
            Haptics.selection()
            action()
        } label: {
            Text(label.uppercased())
                .font(Typography.metricUnit.bold())
                .lineLimit(1)
                .minimumScaleFactor(0.72)
                .foregroundStyle(selected ? (tab ? Ink.studio : comparisonControlForegroundColor) : Ink.secondary)
                .frame(maxWidth: .infinity, minHeight: Space.tapMin)
                .background {
                    if tab {
                        Rectangle()
                            .fill(selected ? Ink.studio : Surface.edge)
                            .frame(height: selected ? 3 : 1)
                            .frame(maxHeight: .infinity, alignment: .bottom)
                    } else {
                        selected ? tint : Surface.cardTintBright
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityValue(selected ? "Selected" : "Not selected")
    }

    private func scrollToPanelTop(_ proxy: ScrollViewProxy) {
        if reduceMotion {
            proxy.scrollTo("comparison-panel-top", anchor: .top)
        } else {
            withAnimation(.spring(response: 0.34, dampingFraction: 0.84)) {
                proxy.scrollTo("comparison-panel-top", anchor: .top)
            }
        }
    }

    // MARK: - Comparison colors

    func comparisonLabelColor(_ tint: MuscleMapTint) -> Color {
        color(ExerciseComparisonPalette.labelRGB(for: tint))
    }

    func comparisonControlFillColor(_ tint: MuscleMapTint) -> Color {
        color(ExerciseComparisonPalette.controlFillRGB(for: tint))
    }

    var comparisonControlForegroundColor: Color {
        color(ExerciseComparisonPalette.controlForegroundRGB)
    }

    private func color(_ rgb: MuscleColor.RGB) -> Color {
        Color(red: rgb.red, green: rgb.green, blue: rgb.blue)
    }
}

#if DEBUG
    #Preview("Exercise comparison instrument") {
        NavigationStack {
            ExerciseComparisonScreen(
                anchor: ExerciseCatalogItem(
                    catalogID: "incline-bench-press",
                    name: "Incline Bench Press",
                    group: .chest,
                    defaultWeight: 115,
                    equipment: .barbell,
                    mechanic: .compound,
                    trainingRole: .push,
                    pattern: .push,
                    direction: .diagonal,
                    planes: [.sagittal],
                    execution: ExecutionInstructions(
                        startingPosition: "Lie on an incline bench with the bar above your shoulders.",
                        movement: "Press the bar upward until your elbows are straight.",
                        endpoint: "Finish with the bar above your upper chest.",
                        returnPhase: "Lower the bar under control.",
                        controlledJoints: "Keep your feet planted and shoulders pulled back.",
                        supportAndPosture: "Stay supported by the bench with a slight arch.",
                        disqualifyingCompensations: ["Do not bounce the bar."],
                        sideOrDirection: nil
                    ),
                    muscleInvolvement: Muscle.Involvement(contributions: [
                        .init(muscle: .pectoralisMajorClavicular, role: .primary),
                        .init(muscle: .deltoidAnterior, role: .secondary),
                        .init(muscle: .triceps, role: .secondary),
                    ])
                ),
                other: ExerciseCatalogItem(
                    catalogID: "overhead-press",
                    name: "Standing Overhead Press",
                    group: .shoulders,
                    defaultWeight: 95,
                    equipment: .barbell,
                    mechanic: .compound,
                    trainingRole: .push,
                    pattern: .push,
                    direction: .vertical,
                    planes: [.sagittal, .frontal],
                    execution: ExecutionInstructions(
                        startingPosition: "Stand with the bar at your collarbones.",
                        movement: "Press the bar overhead until your elbows are straight.",
                        endpoint: "Finish with the bar over the middle of your feet.",
                        returnPhase: "Lower the bar under control.",
                        controlledJoints: "Keep your ribs down and knees unlocked.",
                        supportAndPosture: "Stand unsupported without leaning back.",
                        disqualifyingCompensations: ["Do not drive with the legs."],
                        sideOrDirection: nil
                    ),
                    muscleInvolvement: Muscle.Involvement(contributions: [
                        .init(muscle: .deltoidAnterior, role: .primary),
                        .init(muscle: .pectoralisMajorClavicular, role: .secondary),
                        .init(muscle: .triceps, role: .secondary),
                        .init(muscle: .externalRotators, role: .stabilizer),
                    ])
                )
            )
        }
        .preferredColorScheme(.dark)
    }
#endif
