//
//  HistoryDateGroupSection.swift
//  vivobody
//
//  Monthly totals count individual records while each receipt shows a single PR badge.
//

import SwiftUI
import VivoKit

struct SessionRow: View {
    let session: WorkoutSession
    let unit: WeightUnit
    let hasPR: Bool
    let besideDetail: Bool

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let metric = session.primaryReceiptMetric(unit: unit, volumeDisplayStyle: .full)
        let suffix = metric.kind == .reps ? "reps" : metric.unit
        let value = metric.value + (metric.qualifier ?? "") + (suffix.map { " " + $0 } ?? "")
        let duration = session.duration < 60 ? "<1 min" : "\(Int(session.duration / 60)) min"
        let sets = CountLabel.string(session.totalSets, "set")
        let title = session.distinctMuscleGroupsInOrder.workoutTitle
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout(spacing: Space.lg))
        layout {
            dateStamp
            VStack(alignment: .leading, spacing: Space.xs) {
                HStack {
                    Text(title)
                        .font(.system(.title3, design: .rounded, weight: .semibold))
                        .tracking(-0.5)
                        .foregroundStyle(Ink.training)
                    if hasPR {
                        PRTag()
                    }
                }
                Text("\(duration) · \(sets) · \(value)")
                    .font(Typography.sectionLabel)
                    .foregroundStyle(Ink.secondary)
            }
            if !typeSize.isAccessibilitySize {
                Spacer(minLength: 0)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .padding(.vertical, besideDetail ? Space.sm : Space.lg)
        .overlay(alignment: .bottom) { Rectangle().fill(Surface.edge).frame(height: 0.5) }
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([session.date.formatted(date: .abbreviated, time: .shortened), title, duration, sets, metric.accessibilityLabel].joined(separator: ", ") + (hasPR ? ", Personal record" : ""))
        .accessibilityIdentifier("historySessionRow")
    }

    private var dateStamp: some View {
        VStack(spacing: 0) {
            Text(session.date.formatted(.dateTime.weekday(.abbreviated)).uppercased())
                .font(.caption2.monospaced().bold())
                .tracking(1.2)
                .foregroundStyle(Tint.primaryText)
            Text(session.date.formatted(.dateTime.day(.twoDigits)))
                .font(.system(.title3, design: .monospaced, weight: .semibold))
                .tracking(-1)
                .foregroundStyle(Ink.studio)
        }
        .fixedSize()
        .padding(.horizontal, Space.sm)
        .padding(.vertical, Space.xs)
        .frame(minWidth: 44, minHeight: 44)
        .background {
            DatePlate()
                .fill(LinearGradient(colors: [Surface.cardTintBright, Surface.instrument], startPoint: .topLeading, endPoint: .bottomTrailing))
                .stroke(Surface.edgeBright, lineWidth: 1)
        }
    }
}

private nonisolated struct DatePlate: Shape {
    func path(in rect: CGRect) -> Path {
        let cut: CGFloat = 7
        return Path { path in
            path.move(to: CGPoint(x: rect.minX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX - cut, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + cut))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX + cut, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY - cut))
            path.closeSubpath()
        }
    }
}
