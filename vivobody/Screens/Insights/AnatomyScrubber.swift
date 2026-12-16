//
//  AnatomyScrubber.swift
//  vivobody
//
//  The curve passes through each day's work, not the smoothed history
//  encoded by the sculpture.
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
            // Leave room for the handle beyond the first and last touch cells.
            let margin: CGFloat = 14
            let spacing = proxy.size.width / CGFloat(days.count)
            Canvas { context, size in
                let baseline = size.height - 16
                let points = values.enumerated().map { i, sets in
                    CGPoint(x: margin + (CGFloat(i) + 0.5) * spacing,
                            y: baseline - (baseline - 8) * CGFloat(sets / peak))
                }
                let selected = points[index]
                var line = Path()
                line.move(to: points[0])
                for (a, b) in zip(points, points.dropFirst()) {
                    let mid = (a.x + b.x) / 2
                    line.addCurve(to: b, control1: CGPoint(x: mid, y: a.y), control2: CGPoint(x: mid, y: b.y))
                }
                var area = line
                area.addLine(to: CGPoint(x: points[last].x, y: baseline))
                area.addLine(to: CGPoint(x: points[0].x, y: baseline))
                area.closeSubpath()
                context.drawLayer { trace in
                    trace.fill(area, with: .linearGradient(
                        Gradient(colors: [Tint.primary.opacity(0.46), Tint.primary.opacity(0)]),
                        startPoint: CGPoint(x: 0, y: 8), endPoint: CGPoint(x: 0, y: baseline)
                    ))
                    trace.stroke(line, with: .color(Tint.primary), lineWidth: 1.5)
                    if index < last {
                        trace.blendMode = .destinationOut
                        trace.fill(Path(CGRect(x: selected.x, y: 0, width: size.width - selected.x, height: size.height)),
                                   with: .color(.black.opacity(0.5)))
                    }
                }
                drawCursor(in: &context, at: selected, height: size.height)
            }
            .padding(.horizontal, -margin)
            .accessibilityHidden(true)
            TimelineTouch { point in move(to: point.x, width: proxy.size.width) }
                .accessibilityRepresentation { timelineSlider }
        }
        .frame(height: typeSize.isAccessibilitySize ? 80 : 70)
        .padding(.horizontal, 18)
        .padding(.vertical, 9)
        .background { chartPanel }
    }

    private var timelineSlider: some View {
        Slider(value: Binding(get: { Double(index) }, set: { select(Int($0)) }),
               in: 0 ... Double(last), step: 1)
        {
            Text(muscle.map { "\($0.displayName) training timeline, 12 weeks" } ?? "Training timeline, 12 weeks")
        }
        .accessibilityIdentifier("insightsTimeline")
        .accessibilityValue(date.formatted(date: .long, time: .omitted))
    }

    private var chartPanel: some View {
        Canvas { context, size in
            var grid = Path()
            for week in 1 ..< 12 {
                let x = 18 + (size.width - 36) * CGFloat(week) / 12
                grid.move(to: CGPoint(x: x, y: 0))
                grid.addLine(to: CGPoint(x: x, y: size.height))
            }
            for row in 1 ..< 4 {
                let y = size.height * CGFloat(row) / 4
                grid.move(to: CGPoint(x: 0, y: y))
                grid.addLine(to: CGPoint(x: size.width, y: y))
            }
            context.stroke(grid, with: .color(Surface.cardTint), lineWidth: 0.5)
            var corners = Path()
            for x: CGFloat in [5, size.width - 5] {
                for y: CGFloat in [5, size.height - 5] {
                    corners.move(to: CGPoint(x: x + (x == 5 ? 6 : -6), y: y))
                    corners.addLine(to: CGPoint(x: x, y: y))
                    corners.addLine(to: CGPoint(x: x, y: y + (y == 5 ? 6 : -6)))
                }
            }
            context.stroke(corners, with: .color(Tint.primary.opacity(0.8)), lineWidth: 1)
        }
        .background(Surface.cardTint)
        .border(Surface.edge)
        .allowsHitTesting(false)
    }

    private func drawCursor(in context: inout GraphicsContext, at point: CGPoint, height: CGFloat) {
        let x = point.x
        let bottom = height - 5
        let band = CGRect(x: x - 12, y: 0, width: 24, height: height)
        context.fill(Path(band), with: .color(Tint.primary.opacity(0.21)))
        context.stroke(Path(band), with: .color(Tint.primary.opacity(0.7)), lineWidth: 1)
        context.fill(Path(CGRect(x: band.minX, y: height - 10, width: band.width, height: 10)), with: .color(Tint.primary))

        let ring = Path(ellipseIn: CGRect(x: x - 5, y: point.y - 5, width: 10, height: 10))
        context.fill(ring, with: .color(Tint.primary))
        context.stroke(ring, with: .color(Ink.training), lineWidth: 2)

        var handle = Path()
        for offset: CGFloat in [-1, 1] {
            handle.move(to: CGPoint(x: x + offset * 8, y: bottom - 3))
            handle.addLine(to: CGPoint(x: x + offset * 5, y: bottom))
            handle.addLine(to: CGPoint(x: x + offset * 8, y: bottom + 3))
        }
        context.stroke(handle, with: .color(Surface.background), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
    }

    private func move(to x: CGFloat, width: CGFloat) {
        let target = min(last, max(0, Int(x / max(1, width) * CGFloat(days.count))))
        if target != index {
            select(target)
        }
    }
}

/// Reject vertical pans before recognition so the report scroll can start
/// anywhere on the rail.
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
