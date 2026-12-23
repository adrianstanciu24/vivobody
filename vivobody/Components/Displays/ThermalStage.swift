//
//  ThermalStage.swift
//  vivobody
//
//  Today's workout, exercise previews and mesh inspection share one scene.
//  Browsing never changes the active session's cursor.
//

import SwiftUI
import VivoKit

struct ThermalStage: View {
    let height: CGFloat
    let visible: Bool
    let workout: TodayBodyWorkout

    let selection: UUID?
    let expanded: Bool
    let toggle: () -> Void

    private struct Inspection: Identifiable {
        let muscle: Muscle
        var id: Muscle {
            muscle
        }
    }

    @State private var inViewport = false
    @Environment(TodaySculpture.self) private var sculpture
    @State private var inspection: Inspection?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.appDisplayLayout) private var displayLayout

    var body: some View {
        let exerciseIndex = workout.movements.firstIndex { $0.id == selection }
        let involvement = workout.involvement(at: exerciseIndex)
        let focus = ThermalFocus(
            pose: .framing(involvement),
            exerciseID: exerciseIndex.map { workout.movements[$0].id },
            history: false, pick: nil
        )
        let caption = readout
        let recedes = !reduceMotion && !displayLayout.showsDashboardColumns
        ZStack(alignment: .bottomLeading) {
            ZStack {
                Color.clear
                if sculpture.scene != nil {
                    RotatableBodyModel(
                        renderHeight: height,
                        channels: involvement.anatomyNodeChannels,
                        thermal: focus, thermalVisible: visible && inViewport,
                        todaySculpture: sculpture, onPick: { pick in
                            if let pick {
                                inspect(pick.muscle)
                            }
                        }
                    )
                }
            }
            .frame(height: height)
            .overlay {
                if !sculpture.didPresent, !reduceMotion, !RotatableBodyModel.isStaticBodyForced,
                   let still = UIImage(named: focus.cropped ? "TodayOpeningCropped.png" : "TodayOpening.png")
                {
                    // The camera's field of view is vertical, regardless of pane width.
                    Image(uiImage: still)
                        .resizable()
                        .frame(width: height, height: height)
                        .allowsHitTesting(false)
                        .transition(.opacity)
                }
            }
            .clipped()
            .accessibilityElement()
            .accessibilityLabel("Interactive body model")
            .accessibilityValue(modelDescription(involvement, title: exerciseIndex.map { workout.movements[$0].name } ?? caption.description))
            .accessibilityActions {
                ForEach(involvement.contributions.filter(\.muscle.isVisualized), id: \.muscle) { contribution in
                    Button(contribution.muscle.displayName) {
                        inspect(contribution.muscle)
                    }
                }
            }
            // Keep the camera and touch surface at their measured size. Only
            // the sculpture lags behind the page, under a stationary fade.
            .visualEffect { content, proxy in
                let frame = proxy.frame(in: .scrollView(axis: .vertical))
                let travel = recedes ? min(1, max(0, -frame.minY / max(1, frame.height))) : 0
                let fade = travel * travel * (3 - 2 * travel)
                return content
                    .offset(y: frame.height * travel * 0.28)
                    .opacity(1 - 0.90 * fade)
            }
            .mask { mask(for: focus) }

            Group {
                if workout.movements.isEmpty {
                    caption.face(symbol: nil)
                        .accessibilityElement(children: .combine)
                } else {
                    Button(action: toggle) {
                        caption.face(symbol: expanded ? "chevron.up" : "chevron.down")
                    }
                    .accessibilityLabel(caption.description)
                    .accessibilityValue(expanded ? "Expanded" : "Collapsed")
                    .accessibilityHint(expanded ? "Hide exercises" : "Show exercises")
                    .accessibilityIdentifier("todayExercisePreview")
                }
            }
            .buttonStyle(.plain)
            .foregroundStyle(Ink.studio)
            .padding(.horizontal, Space.gutter)
            .padding(.bottom, Space.xs)
        }
        .frame(height: height)
        .onAppear { sculpture.prepare() }
        .onScrollVisibilityChange(threshold: 0.15) { inViewport = $0 }
        .onChange(of: workout.phase) { inspection = nil }
        .onChange(of: workout.movements.map(\.id)) { inspection = nil }
        .sheet(item: $inspection) { item in
            MuscleSheet(muscle: item.muscle, workout: workout)
        }
    }

    private func inspect(_ muscle: Muscle) {
        Haptics.soft()
        inspection = Inspection(muscle: muscle)
    }

    private func mask(for focus: ThermalFocus) -> some View {
        LinearGradient(stops: [
            .init(color: focus.cropped ? .clear : .white, location: 0.075),
            .init(color: .white, location: 0.21),
            .init(color: .white, location: focus.wide ? 0.83 : 0.63),
            .init(color: .clear, location: focus.wide ? 0.94 : 0.92)
        ], startPoint: .top, endPoint: .bottom)
    }

    private var readout: Readout {
        if workout.phase == .empty || workout.phase == .rest {
            return Readout(title: workout.name, detail: workout.estimate)
        }
        let count = CountLabel.string(workout.movements.count, "exercise")
        let sets = CountLabel.string(workout.movements.reduce(0) { $0 + $1.sets }, "set")
        return Readout(label: workout.phase.rawValue, title: workout.name,
                       detail: "\(count)  ·  \(workout.estimate ?? sets)",
                       badge: workout.phase == .completed)
    }

    private func modelDescription(_ involvement: Muscle.Involvement, title: String) -> String {
        let muscles = involvement.contributions.filter(\.muscle.isVisualized).map {
            "\($0.muscle.displayName), \($0.role.displayName)"
        }
        return ([title] + muscles).joined(separator: ". ")
    }

    private struct Readout {
        var label: String?
        let title: String
        var detail: String?
        var badge = false

        var description: String {
            [label, title, detail].compactMap(\.self).joined(separator: ", ")
        }

        func face(symbol: String?) -> some View {
            VStack(alignment: .leading, spacing: Space.xs) {
                if let label, badge {
                    Text(label)
                        .font(.system(.caption, design: .monospaced, weight: .semibold))
                        .tracking(1)
                        .textCase(.uppercase)
                        .foregroundStyle(Surface.instrument)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Tint.primary, in: RoundedRectangle(cornerRadius: 3, style: .continuous))
                } else if let label {
                    Text(label).instrumentCaption()
                }
                HStack(alignment: .firstTextBaseline, spacing: Space.sm) {
                    Text(title)
                        .font(.system(.title2, weight: .medium))
                        .tracking(-0.65)
                        .lineLimit(2)
                    if let symbol {
                        Image(systemName: symbol).font(.system(.footnote, weight: .medium))
                    }
                }
                if let detail {
                    Text(detail).font(.subheadline).foregroundStyle(Ink.studio.opacity(0.78))
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.72)
            .multilineTextAlignment(.leading)
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .frame(maxWidth: .infinity, minHeight: Space.tapMin, alignment: .leading)
            .contentShape(Rectangle())
        }
    }
}

private struct MuscleSheet: View {
    let muscle: Muscle
    let workout: TodayBodyWorkout

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let rows = workout.movements.filter { $0.involvement.role(for: muscle) != nil }
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.sm) {
                    if rows.isEmpty {
                        Text(workout.movements.isEmpty ? workout.name : "Not in this workout")
                            .foregroundStyle(Ink.secondary)
                    } else {
                        Text(workout.setLabel(rows.reduce(0) { $0 + $1.sets }))
                            .instrumentCaption()
                        ForEach(rows, id: \.id) { row in
                            Divider()
                            HStack {
                                Text(row.name)
                                Spacer()
                                Text(CountLabel.string(row.sets, "set"))
                                    .foregroundStyle(Ink.secondary)
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(Space.gutter)
            }
            .navigationTitle(muscle.displayName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Close", systemImage: "xmark") { dismiss() }
                }
            }
        }
        .presentationDetents([.height(260), .large])
        .presentationDragIndicator(.visible)
    }
}
