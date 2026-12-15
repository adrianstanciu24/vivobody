//
//  AnatomyScrubber.swift
//  vivobody
//
//  One position per calendar day. The height of a tick describes that
//  day's work, not the smoothed history encoded by the sculpture.
//

import SwiftUI
import VivoKit

struct AnatomyScrubber: View {
    let days: [AnatomyTimeline.Day]
    let index: Int
    let muscle: Muscle?
    let select: (Int) -> Void

    @Environment(\.dynamicTypeSize) private var typeSize

    private var date: Date {
        days[index].date
    }

    private var last: Int {
        days.count - 1
    }

    var body: some View {
        let header = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Space.xs))
            : AnyLayout(HStackLayout(spacing: Space.xs))
        let daily = "\(InsightsFormat.setsLabel(days[index].sets(for: muscle))) effective sets"
        VStack(spacing: Space.xs) {
            header {
                VStack(alignment: .leading, spacing: 1) {
                    Text(date, format: .dateTime.day().month(.abbreviated).year())
                        .font(.system(.title2, design: .rounded, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(Ink.training)
                        .accessibilityIdentifier("insightsSelectedDay")
                        .accessibilityValue("\(daily) on this day")
                    Text(daily)
                        .font(Typography.caption)
                        .foregroundStyle(Ink.secondary)
                        .accessibilityHidden(true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                HStack(spacing: 0) {
                    control("chevron.left", "Previous day", index - 1)
                    control("chevron.right", "Next day", index + 1)
                    control("arrow.right.to.line", "Return to today", last)
                }
            }
            rail
                .insightDetents(index)
            HStack {
                Text(days[0].date, format: .dateTime.day().month(.abbreviated))
                Spacer()
                Text("12 weeks")
                Spacer()
                Text("Today")
            }
            .instrumentCaption()
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .accessibilityHidden(true)
        }
    }

    private func control(_ icon: String, _ label: String, _ target: Int) -> some View {
        Button { select(target) } label: {
            Image(systemName: icon)
                .font(.system(size: 17, weight: .medium))
                .frame(width: Space.tapMin, height: Space.tapMin)
                .contentShape(Rectangle())
        }
        .foregroundStyle(Ink.training.opacity(target == index || !days.indices.contains(target) ? 0.38 : 1))
        .buttonStyle(.plain)
        .disabled(target == index || !days.indices.contains(target))
        .accessibilityLabel(Text(label))
    }

    private var rail: some View {
        let values = days.map { $0.sets(for: muscle) }
        let peak = max(1, values.max() ?? 0)
        return GeometryReader { proxy in
            Canvas { context, size in
                let spacing = size.width / CGFloat(days.count)
                for (i, sets) in values.enumerated() {
                    let x = (CGFloat(i) + 0.5) * spacing
                    let major = (last - i).isMultiple(of: 7)
                    let height = sets > 0
                        ? 12 + (size.height - 22) * CGFloat(sets / peak)
                        : major ? 12.0 : 5.0
                    let width = min(2.5, spacing * 0.62)
                    let rect = CGRect(x: x - width / 2, y: size.height - height - 4, width: width, height: height)
                    let color = sets > 0 ? Tint.primary : Ink.training.opacity(major ? 0.62 : 0.32)
                    context.fill(Path(rect), with: .color(color.opacity(i > index ? 0.5 : 1)))
                }
                let x = (CGFloat(index) + 0.5) * spacing
                context.fill(Path(CGRect(x: x - 1, y: 4, width: 2, height: size.height - 4)), with: .color(Ink.training))
                context.fill(Path(ellipseIn: CGRect(x: x - 4, y: 0, width: 8, height: 8)), with: .color(Ink.training))
            }
            .overlay {
                TimelineTouch { point in move(to: point.x, width: proxy.size.width) }
            }
        }
        .frame(height: typeSize.isAccessibilitySize ? 64 : 54)
        .accessibilityRepresentation {
            Slider(value: Binding(get: { Double(index) }, set: { select(Int($0)) }),
                   in: 0 ... Double(last), step: 1)
            {
                Text(muscle.map { "\($0.displayName) training timeline, 12 weeks" } ?? "Training timeline, 12 weeks")
            }
            .accessibilityIdentifier("insightsTimeline")
            .accessibilityValue(date.formatted(date: .long, time: .omitted))
        }
    }

    private func move(to x: CGFloat, width: CGFloat) {
        let target = min(last, max(0, Int(x / max(1, width) * CGFloat(days.count))))
        if target != index {
            select(target)
        }
    }
}

/// Reject vertical pans before recognition so the report scroll can start
/// anywhere on the rail, even on a work tick.
struct TimelineTouch: UIViewRepresentable {
    let move: (CGPoint) -> Void

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.addGestureRecognizer(HorizontalPanGesture(target: context.coordinator, action: #selector(Coordinator.track)))
        view.addGestureRecognizer(UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.track)))
        return view
    }

    func updateUIView(_: UIView, context: Context) {
        context.coordinator.move = move
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(move: move)
    }

    @MainActor
    final class Coordinator: NSObject {
        var move: (CGPoint) -> Void

        init(move: @escaping (CGPoint) -> Void) {
            self.move = move
        }

        @objc func track(_ gesture: UIGestureRecognizer) {
            guard gesture.state != .cancelled, gesture.state != .failed else { return }
            move(gesture.location(in: gesture.view))
        }
    }
}
