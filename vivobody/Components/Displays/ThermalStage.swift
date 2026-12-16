//
//  ThermalStage.swift
//  vivobody
//
//  Today's workout, exercise previews and mesh inspection share one scene.
//  Browsing never changes the active session's cursor.
//

import SwiftUI
import VivoKit

/// Refuse vertical pans before recognition. Checking the direction on release
/// is too late for the enclosing Today scroll view to take over the gesture.
private struct PreviewPan: UIGestureRecognizerRepresentable {
    let step: (Int) -> Void

    func makeCoordinator(converter _: CoordinateSpaceConverter) -> Coordinator {
        Coordinator()
    }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let pan = UIPanGestureRecognizer()
        pan.delegate = context.coordinator
        return pan
    }

    func handleUIGestureRecognizerAction(_ pan: UIPanGestureRecognizer, context _: Context) {
        let distance = pan.translation(in: pan.view).x
        if pan.state == .ended, abs(distance) >= 22 {
            step(distance < 0 ? 1 : -1)
        }
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
            guard let pan = recognizer as? UIPanGestureRecognizer else { return false }
            let velocity = pan.velocity(in: pan.view)
            return abs(velocity.x) > abs(velocity.y)
        }
    }
}

struct ThermalStage: View {
    let height: CGFloat
    let visible: Bool
    let workout: TodayBodyWorkout

    @State private var inViewport = false
    @State private var pick: ThermalFocus.Pick?
    @State private var preview: Int?
    @State private var sourceIndex = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.appDisplayLayout) private var displayLayout

    private var page: Int {
        preview ?? workout.current.map { $0 + 1 } ?? 0
    }

    private var exerciseIndex: Int? {
        workout.movements.indices.contains(page - 1) ? page - 1 : nil
    }

    var body: some View {
        let involvement = workout.involvement(at: exerciseIndex)
        let focus = ThermalFocus(
            pose: .framing(involvement),
            exerciseID: exerciseIndex.map { workout.movements[$0].id },
            history: false, pick: pick
        )
        let caption = readout
        let recedes = !reduceMotion && !displayLayout.showsDashboardColumns
        ZStack(alignment: .bottomLeading) {
            RotatableBodyModel(
                renderHeight: height,
                channels: involvement.anatomyNodeChannels,
                thermal: focus, thermalVisible: visible && inViewport, onPick: select
            )
            .accessibilityElement()
            .accessibilityLabel("Interactive body model")
            .accessibilityValue(modelDescription(involvement, caption: caption))
            .overlay {
                if pick != nil {
                    leader
                        .transition(.opacity.animation(reduceMotion ? nil : .easeIn(duration: 0.15).delay(0.34)))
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

            controls(caption)
                .buttonStyle(.plain)
                .foregroundStyle(Ink.studio)
                .padding(.horizontal, Space.gutter)
                .padding(.bottom, Space.xs)
        }
        .frame(height: height)
        .onScrollVisibilityChange(threshold: 0.15) { inViewport = $0 }
        .onChange(of: workout.phase) { reset() }
        .onChange(of: workout.current) { reset() }
        .onChange(of: workout.movements.map(\.id)) { reset() }
    }

    private func mask(for focus: ThermalFocus) -> some View {
        LinearGradient(stops: [
            .init(color: focus.cropped ? .clear : .white, location: 0.075),
            .init(color: .white, location: 0.21),
            .init(color: .white, location: focus.wide ? 0.83 : 0.63),
            .init(color: .clear, location: focus.wide ? 0.94 : 0.92)
        ], startPoint: .top, endPoint: .bottom)
    }

    private var leader: some View {
        GeometryReader { proxy in
            let target = CGPoint(x: proxy.size.width / 2, y: proxy.size.height / 2)
            Path { path in
                path.move(to: target)
                path.addLine(to: CGPoint(x: Space.gutter + 8, y: proxy.size.height * 0.69))
                path.addLine(to: CGPoint(x: Space.gutter + 8, y: proxy.size.height * 0.80))
            }
            .stroke(Ink.studio.opacity(0.78), lineWidth: 0.8)
            Circle().fill(Ink.studio).frame(width: 6, height: 6).position(target)
        }
        .shadow(color: .black, radius: 2)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func controls(_ caption: Readout) -> some View {
        VStack(alignment: .leading, spacing: Space.sm) {
            if pick == nil, !workout.movements.isEmpty {
                pager
            }
            controlRow(caption)
        }
    }

    /// The first segment is the whole workout; each one after it is an
    /// exercise, so the track shows that swiping stays inside one workout.
    private var pager: some View {
        HStack(spacing: 4) {
            ForEach(0 ... workout.movements.count, id: \.self) { index in
                Capsule()
                    .fill(index == page ? Tint.primary : Ink.studio.opacity(0.3))
                    .frame(width: index == page ? 18 : 6, height: 3)
            }
        }
        .animation(reduceMotion ? nil : .snappy(duration: 0.2), value: page)
        .shadow(color: .black.opacity(0.6), radius: 2)
        .accessibilityHidden(true)
    }

    private func controlRow(_ caption: Readout) -> some View {
        HStack(spacing: Space.sm) {
            if pick != nil && sources.count < 2 || pick == nil && workout.movements.isEmpty {
                caption.face(symbol: nil)
                    .accessibilityElement(children: .combine)
            } else {
                caption.face(symbol: "chevron.right")
                    .onTapGesture { step(1) }
                    .accessibilityElement(children: .ignore)
                    .accessibilityAddTraits(.isButton)
                    .accessibilityLabel(caption.description)
                    .accessibilityHint("Shows the next exercise")
                    .accessibilityAction { step(1) }
                    .accessibilityAction(named: "Previous exercise") { step(-1) }
                    .accessibilityIdentifier("todayExercisePreview")
            }
            if pick != nil {
                control("xmark", label: "Close muscle focus") { select(nil) }
            }
        }
        .contentShape(Rectangle())
        .gesture(PreviewPan(step: step))
    }

    private func control(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 17, weight: .medium))
                .frame(width: Space.tapMin, height: Space.tapMin)
                .overlay { Circle().strokeBorder(Ink.primary.opacity(0.32)) }
                .contentShape(Rectangle())
        }
        .accessibilityLabel(label)
    }

    private func reset() {
        preview = nil
        pick = nil
        sourceIndex = 0
    }

    private func select(_ next: ThermalFocus.Pick?) {
        guard next != pick else { return }
        if next == nil {
            Haptics.selection(playsSound: false)
        } else {
            Haptics.soft(playsSound: false)
        }
        sourceIndex = 0
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.15)) {
            pick = next
        }
    }

    private func step(_ direction: Int) {
        if pick != nil {
            let count = sources.count
            guard count > 1 else { return }
            sourceIndex = (sourceIndex + direction + count) % count
        } else {
            let count = workout.movements.count + 1
            guard count > 1 else { return }
            preview = (page + direction + count) % count
        }
        Haptics.tick(playsSound: false)
    }

    private var sources: [TodayBodyWorkout.Movement] {
        guard let muscle = pick?.muscle else { return [] }
        return workout.movements.filter { $0.involvement.role(for: muscle) != nil }
    }

    private var readout: Readout {
        if let muscle = pick?.muscle {
            if workout.movements.isEmpty {
                return Readout(title: muscle.displayName)
            }
            let rows = sources
            let sets = rows.reduce(0) { $0 + $1.sets }
            let index = rows.indices.contains(sourceIndex) ? sourceIndex : 0
            let position = rows.count > 1 ? "\(index + 1)/\(rows.count) · " : ""
            let detail = rows.isEmpty ? "Not in this workout" : position + rows[index].name
            return Readout(label: setLabel(sets), title: muscle.displayName, detail: detail)
        }
        if let exerciseIndex {
            let row = workout.movements[exerciseIndex]
            let number = String(format: "%02d / %02d", page, workout.movements.count)
            let context = switch workout.phase {
            case .active: exerciseIndex == workout.current ? workout.phase.rawValue : "Preview"
            default: workout.name
            }
            return Readout(label: "\(context) · \(number)", title: row.name, detail: setLabel(row.sets))
        }
        if workout.phase == .empty || workout.phase == .rest {
            return Readout(title: workout.name, detail: workout.estimate)
        }
        let count = CountLabel.string(workout.movements.count, "exercise")
        let sets = CountLabel.string(workout.movements.reduce(0) { $0 + $1.sets }, "set")
        return Readout(label: workout.phase.rawValue, title: workout.name,
                       detail: "\(count)  ·  \(workout.estimate ?? sets)",
                       badge: workout.phase == .completed)
    }

    private func setLabel(_ sets: Int) -> String {
        CountLabel.string(sets, workout.logged ? "logged set" : "planned set")
    }

    private func modelDescription(_ involvement: Muscle.Involvement, caption: Readout) -> String {
        if pick != nil {
            return caption.description
        }
        let muscles = involvement.contributions.filter(\.muscle.isVisualized).map {
            "\($0.muscle.displayName), \($0.role.displayName)"
        }
        return ([caption.description] + muscles).joined(separator: ". ")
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
