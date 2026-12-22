//
//  HeatWidget.swift
//  vivobody
//
//  A figure that glows where you trained in the last seven days, and the muscle group
//  you have left alone the longest.
//

import SwiftUI
import VivoKit
import WidgetKit

struct HeatWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetShared.recoveryKind, provider: boardProvider) { entry in
            HeatView(board: entry.snapshot, date: entry.date)
                .widgetURL(URL(string: "vivobody://insights"))
        }
        .configurationDisplayName("Muscles Trained")
        .description("Sets per muscle group over seven days, or the group you trained longest ago.")
        .supportedFamilies([.systemSmall, .systemLarge])
        .contentMarginsDisabled()
    }
}

struct HeatView: View {
    let board: TrainingBoard
    let date: Date
    @Environment(\.widgetFamily) private var family

    var body: some View {
        if family == .systemLarge {
            large
        } else {
            small
        }
    }

    // MARK: Large

    private var large: some View {
        let sets = board.recentSets(ending: date)
        let peak = Double(max(1, sets.values.max() ?? 1))
        let total = sets.values.reduce(0, +)
        let rear = (sets["Back"] ?? 0) > max(sets["Chest"] ?? 0, sets["Core"] ?? 0)
        let trained = TrainingBoard.muscleGroups.filter { (sets[$0] ?? 0) > 0 }
        return WidgetPlate(design: .largePlate) { plate in
            let figure = CGRect(x: (plate.size.width - 364) / 2, y: -12, width: 364, height: 364 * 1.4)
            ZStack(alignment: .topLeading) {
                ZStack(alignment: .topLeading) {
                    PlateImage(rear ? "Body/FigureRear" : "Body/FigureFront", frame: figure)
                    ForEach(trained, id: \.self) { group in
                        let name = group + (rear ? "Rear" : "Front")
                        if let glow = WidgetGlow.frames[name] {
                            PlateImage("Body/Glow" + name,
                                       frame: CGRect(x: figure.minX + glow.minX * figure.width, y: figure.minY + glow.minY * figure.height,
                                                     width: glow.width * figure.width, height: glow.height * figure.height),
                                       opacity: 0.3 + 0.7 * Double(sets[group] ?? 0) / peak)
                        }
                    }
                }
                .dissolves(.top, .bottom, from: 0.66, to: 0.98, in: plate.size)
                ForEach(trained, id: \.self) { group in
                    if let callout = HeatCallout.all[rear]?[group] {
                        HeatLabel(name: group, sets: sets[group] ?? 0, callout: callout, figure: figure, plate: plate)
                    }
                }
                HStack {
                    Text("Last 7 days")
                    Spacer()
                    Text(total == 0 ? "No sets" : total == 1 ? "1 set" : "\(total) sets")
                }
                .font(plate.label(14, .semibold)).foregroundStyle(Ink.studio)
                .pinned(.bottomLeading)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(spoken(sets, trained: trained, total: total))
        } background: {
            ZStack {
                LinearGradient(stops: [
                    .init(color: Color(white: 0.3), location: 0), .init(color: Color(white: 0.42), location: 0.4),
                    .init(color: Color(white: 0.37), location: 0.6), .init(color: Color(white: 0.2), location: 1),
                ], startPoint: .leading, endPoint: .trailing)
                LinearGradient(stops: [.init(color: .clear, location: 0.5), .init(color: .black, location: 0.97)], startPoint: .top, endPoint: .bottom)
            }
        }
    }

    private func spoken(_ sets: [String: Int], trained: [String], total: Int) -> String {
        guard total > 0 else { return String(localized: "No sets in the last 7 days") }
        let groups = trained.map { "\($0) \(sets[$0] ?? 0)" }.joined(separator: ", ")
        return String(localized: "\(total) sets in the last 7 days. \(groups)")
    }

    // MARK: Small

    private var small: some View {
        let rested = board.longestRested(on: date)
        let when = switch rested?.days {
        case nil: String(localized: "No workouts yet")
        case 0: String(localized: "Today")
        case 1: String(localized: "Yesterday")
        case let days?: String(localized: "\(days) days ago")
        }
        return WidgetPlate(design: .smallPlate) { plate in
            ZStack(alignment: .topLeading) {
                PlateImage(FigureArt.close(rested?.group), frame: FigureArt.closeFrame(rested?.group, width: 236, focus: CGPoint(x: 89, y: 57)))
                    .grayscale(1).brightness(-0.1)
                    .dissolves(.top, .bottom, from: 0.42, to: 0.86, in: plate.size)
                Viewfinder(rect: CGRect(x: 41, y: 14, width: 96, height: 86))
                    .stroke(.white, lineWidth: 2)
                MuscleWord(text: rested?.group ?? "Body", size: 36, width: plate.size.width - 26, origin: CGPoint(x: 13, y: plate.size.height - 37))
                Text(when).font(plate.label(14)).foregroundStyle(Ink.studio).pinned(.bottomLeading, x: 15)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(rested.map { "\($0.group): \(when)" } ?? when)
        } background: {
            StudioBackdrop()
        }
    }
}

private nonisolated struct Viewfinder: Shape {
    let rect: CGRect

    func path(in _: CGRect) -> Path {
        var path = Path()
        for (x, dx) in [(rect.minX, 10.0), (rect.maxX, -10.0)] {
            for (y, dy) in [(rect.minY, 10.0), (rect.maxY, -10.0)] {
                path.move(to: CGPoint(x: x, y: y + dy))
                path.addLine(to: CGPoint(x: x, y: y))
                path.addLine(to: CGPoint(x: x + dx, y: y))
            }
        }
        return path
    }
}

private struct HeatCallout {
    /// Point on the figure image, as a fraction of its size.
    let target: CGPoint
    /// Where the line meets the text, on a large plate.
    let label: CGPoint
    var trails = false

    static let all: [Bool: [String: HeatCallout]] = [
        false: [
            "Chest": .init(target: CGPoint(x: 0.44, y: 0.27), label: CGPoint(x: 76, y: 64)),
            "Arms": .init(target: CGPoint(x: 0.285, y: 0.34), label: CGPoint(x: 66, y: 152)),
            "Core": .init(target: CGPoint(x: 0.46, y: 0.37), label: CGPoint(x: 92, y: 268)),
            "Shoulders": .init(target: CGPoint(x: 0.665, y: 0.245), label: CGPoint(x: 276, y: 64), trails: true),
            "Back": .init(target: CGPoint(x: 0.622, y: 0.32), label: CGPoint(x: 296, y: 168), trails: true),
            "Legs": .init(target: CGPoint(x: 0.57, y: 0.55), label: CGPoint(x: 290, y: 284), trails: true),
        ],
        true: [
            "Back": .init(target: CGPoint(x: 0.47, y: 0.33), label: CGPoint(x: 76, y: 64)),
            "Arms": .init(target: CGPoint(x: 0.255, y: 0.34), label: CGPoint(x: 66, y: 152)),
            "Shoulders": .init(target: CGPoint(x: 0.64, y: 0.24), label: CGPoint(x: 276, y: 64), trails: true),
            "Chest": .init(target: CGPoint(x: 0.61, y: 0.3), label: CGPoint(x: 300, y: 140), trails: true),
            "Core": .init(target: CGPoint(x: 0.595, y: 0.4), label: CGPoint(x: 288, y: 270), trails: true),
            "Legs": .init(target: CGPoint(x: 0.6, y: 0.55), label: CGPoint(x: 276, y: 316), trails: true),
        ],
    ]
}

private struct HeatLabel: View {
    let name: String
    let sets: Int
    let callout: HeatCallout
    let figure: CGRect
    let plate: PlateContext

    var body: some View {
        let label = CGPoint(x: callout.trails ? plate.size.width - (364 - callout.label.x) : callout.label.x, y: callout.label.y)
        let target = CGPoint(x: figure.minX + callout.target.x * figure.width, y: figure.minY + callout.target.y * figure.height)
        let room = (callout.trails ? plate.size.width - label.x : label.x) - 8
        Path { path in
            path.move(to: label)
            path.addLine(to: target)
        }
        .stroke(.white.opacity(0.55), lineWidth: 1)
        Circle().fill(.white).frame(width: 4, height: 4).offset(x: target.x - 2, y: target.y - 2)
        VStack(alignment: callout.trails ? .leading : .trailing, spacing: 0) {
            Text(name).font(.system(size: 14, weight: .semibold)).tracking(-0.3).foregroundStyle(Ink.studio)
            Text(sets == 1 ? "1 set" : "\(sets) sets").font(.system(size: 13)).foregroundStyle(.white.opacity(0.7))
        }
        .lineLimit(1).minimumScaleFactor(0.8)
        .frame(width: room, alignment: callout.trails ? .leading : .trailing)
        .offset(x: callout.trails ? label.x + 4 : label.x - 4 - room, y: label.y - 17)
    }
}
