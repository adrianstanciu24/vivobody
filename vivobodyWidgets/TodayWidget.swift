//
//  TodayWidget.swift
//  vivobody
//
//  The muscles today's routine trains, lit on the figure as the Today screen shows them.
//

import SwiftUI
import VivoKit
import WidgetKit

struct TodayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetShared.upNextKind, provider: boardProvider) { entry in
            TodayView(plan: entry.snapshot.plan(on: entry.date), date: entry.date, easeOff: entry.snapshot.easeOff)
        }
        .configurationDisplayName("Today’s Workout")
        .description("The muscles you train today, ready to start.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryCircular, .accessoryRectangular, .accessoryInline])
        .contentMarginsDisabled()
    }
}

struct TodayView: View {
    let plan: TodayPlan
    let date: Date
    var easeOff = false
    @Environment(\.widgetFamily) private var family

    private var day: String {
        plan.day(from: date)
    }

    private var routineName: String {
        plan.routine?.name ?? String(localized: "Empty workout")
    }

    private var nextLine: String {
        guard let routine = plan.routine else {
            return plan.state == .open ? String(localized: "Empty workout") : String(localized: "Nothing planned")
        }
        return plan.state == .train ? routine.name : "\(routine.name), \(day)"
    }

    var body: some View {
        switch family {
        case .accessoryInline:
            Text(plan.routine == nil ? "Start a workout" : "\(day) · \(routineName)").widgetURL(plan.start)
        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                VStack(spacing: 0) {
                    Text((plan.routine?.groups.first ?? "Train").uppercased())
                        .font(.system(size: 17, weight: .bold)).tracking(-0.5)
                    Text(day).font(.system(size: 13))
                }
                .lineLimit(1).minimumScaleFactor(0.5).padding(.horizontal, 7)
            }
            .containerBackground(for: .widget) { Color.clear }
            .accessibilityElement(children: .combine)
            .widgetURL(plan.start)
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 0) {
                Text(plan.word.uppercased()).font(.system(size: 26, weight: .bold, design: .rounded)).tracking(-0.8)
                    .widgetAccentable()
                Text(nextLine).font(.system(size: 14, weight: .medium))
            }
            .lineLimit(1).minimumScaleFactor(0.7)
            .frame(maxWidth: .infinity, alignment: .leading)
            .containerBackground(for: .widget) { Color.clear }
            .accessibilityElement(children: .combine)
            .widgetURL(plan.start)
        case .systemLarge: large
        case .systemMedium: medium
        default: small
        }
    }

    // MARK: Large

    private var large: some View {
        WidgetPlate(design: .largePlate) { plate in
            let figure = FigureArt.portrait(plan, in: plate.size)
            ZStack(alignment: .topLeading) {
                MuscleWord(text: plan.word, size: 132, width: plate.size.width - 28, origin: CGPoint(x: 14, y: 29),
                           hangsFromCaps: true, centered: true)
                    .frame(width: plate.size.width, height: plate.size.height, alignment: .topLeading)
                    .overlay(alignment: .topLeading) {
                        // Tinted artwork turns translucent, so its outline has to be cut from the word.
                        if !plate.fullColor {
                            figure.image.resizable()
                                .frame(width: figure.frame.width, height: figure.frame.height)
                                .offset(x: figure.frame.minX, y: figure.frame.minY)
                                .blendMode(.destinationOut)
                        }
                    }
                    .compositingGroup()
                    .accessibilityHidden(true)
                PlateImage(image: figure.image, frame: figure.frame, glows: figure.glows)
                    .dissolves(.top, .bottom, from: figure.fade, to: 0.85, in: plate.size)
                VStack(spacing: 6) {
                    VStack(spacing: 5) {
                        HStack {
                            Text(leadingNote)
                            Spacer()
                            Text(trailingNote)
                        }
                        .font(plate.mono).tracking(0.5).textCase(.uppercase)
                        HStack(alignment: .firstTextBaseline) {
                            Text(plan.routine?.name ?? emptyTitle).font(plate.label(22, .semibold)).tracking(-0.7)
                            Spacer()
                            if let count = plan.routine?.exercises.count {
                                Text(count == 1 ? "1 exercise" : "\(count) exercises").font(plate.label(14, .regular)).foregroundStyle(Color.white.opacity(0.68))
                            }
                        }
                    }
                    .padding(.horizontal, 2)
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel(spoken)
                    StartButton(title: plan.state == .train || plan.state == .open ? "Start workout" : "Start early",
                                url: plan.start, plate: plate, height: 48)
                }
                .lineLimit(1).minimumScaleFactor(0.7)
                .padding(14)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            }
        } background: {
            StudioBackdrop(from: 0.46, to: 0.8)
        }
        .widgetURL(URL(string: "vivobody://today"))
    }

    private var emptyTitle: String {
        plan.state == .done ? String(localized: "Nothing planned") : String(localized: "Empty workout")
    }

    private var leadingNote: String {
        switch plan.state {
        case .train, .open: String(localized: "Today")
        case .rest, .done: String(localized: "Next")
        }
    }

    private var trailingNote: String {
        switch plan.state {
        case .train:
            if easeOff {
                return String(localized: "Keep it light")
            }
            return plan.routine?.minutes.map { String(localized: "~\($0) min") } ?? ""
        case .rest, .done: return plan.routine == nil ? "" : day
        case .open: return ""
        }
    }

    // MARK: Medium

    private var medium: some View {
        WidgetPlate(design: .mediumPlate) { plate in
            let figure = FigureArt.close(plan, width: 262, focus: CGPoint(x: plate.size.width - 92, y: 84))
            ZStack(alignment: .topLeading) {
                PlateImage(image: figure.image, frame: figure.frame, glows: figure.glows)
                    .dissolves(.trailing, .leading, from: 0.3, to: 0.54, in: plate.size)
                    .dissolves(.top, .bottom, from: 0.6, to: 1, floor: 0.25, in: plate.size)
                Text("Today").font(plate.mono).tracking(0.5).textCase(.uppercase).pinned(.topLeading)
                    .accessibilityHidden(true)
                MuscleWord(text: plan.word, size: 56, width: 206, origin: CGPoint(x: 14, y: 83))
                    .accessibilityHidden(true)
                HStack(spacing: 4) {
                    Text(mediumLine)
                    if plan.state == .train, let minutes = plan.routine?.minutes {
                        Text("· \(minutes) min").foregroundStyle(Color.white.opacity(0.68)).layoutPriority(1)
                    }
                }
                .font(plate.label(14, .regular)).tracking(-0.1).lineLimit(1).minimumScaleFactor(0.8)
                .frame(width: 200, alignment: .leading)
                .offset(x: 16, y: 91)
                .accessibilityElement(children: .combine)
                .accessibilityLabel(spoken)
                StartButton(title: plan.state == .train || plan.state == .open ? "Start" : "Start early", url: plan.start, plate: plate, height: 44)
                    .frame(width: 142)
                    .padding(.leading, 14).padding(.bottom, 12)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
            }
        } background: {
            ZStack {
                Color.black
                LinearGradient(stops: [.init(color: .clear, location: 0.3), .init(color: Color(white: 0.3), location: 0.62), .init(color: Color(white: 0.24), location: 1)],
                               startPoint: .leading, endPoint: .trailing)
                LinearGradient(colors: [.clear, .black.opacity(0.85)], startPoint: UnitPoint(x: 0.5, y: 0.45), endPoint: .bottom)
            }
        }
        .widgetURL(URL(string: "vivobody://today"))
    }

    private var mediumLine: String {
        plan.state == .train || plan.routine == nil ? (plan.routine?.name ?? emptyTitle) : "\(routineName), \(day)"
    }

    // MARK: Small

    private var small: some View {
        WidgetPlate(design: .smallPlate) { plate in
            let figure = FigureArt.close(plan, width: 236, focus: CGPoint(x: 85, y: 60))
            ZStack(alignment: .topLeading) {
                PlateImage(image: figure.image, frame: figure.frame, glows: figure.glows)
                    .dissolves(.top, .bottom, from: 0.4, to: 0.86, in: plate.size)
                MuscleWord(text: plan.word, size: 47, width: plate.size.width - 26, origin: CGPoint(x: 13, y: plate.size.height - 40))
                HStack {
                    Text(nextLine)
                    Spacer(minLength: 4)
                    if plan.state == .train || plan.state == .open {
                        Image(systemName: "arrow.right").fontWeight(.semibold).foregroundStyle(Tint.primary).widgetAccentable()
                    }
                }
                .font(plate.label(14)).tracking(-0.2)
                .pinned(.bottomLeading, x: 15)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(spoken)
        } background: {
            StudioBackdrop()
        }
        .widgetURL(plan.state == .train || plan.state == .open ? plan.start : URL(string: "vivobody://today"))
    }

    private var spoken: String {
        let muscles = plan.routine?.groups.joined(separator: ", ") ?? ""
        switch plan.state {
        case .train: return String(localized: "Today: \(routineName). \(muscles)")
        case .rest: return String(localized: "Rest day. Next: \(nextLine)")
        case .done: return plan.routine == nil ? String(localized: "Done for today") : String(localized: "Done for today. Next: \(nextLine)")
        case .open: return String(localized: "Nothing planned today. Start an empty workout")
        }
    }
}

private struct StartButton: View {
    let title: LocalizedStringKey
    let url: URL?
    let plate: PlateContext
    let height: CGFloat

    var body: some View {
        if let url {
            Link(destination: url) {
                HStack {
                    Text(title)
                    Spacer()
                    Image(systemName: "arrow.right").font(.system(size: 14, weight: .semibold))
                }
                .font(plate.label(16, .semibold)).tracking(-0.3)
                .foregroundStyle(plate.fullColor ? Color(white: 0.04) : .white)
                .padding(.horizontal, 16)
                .frame(maxWidth: .infinity, minHeight: height, maxHeight: height)
                .background(Ink.studio.opacity(plate.fullColor ? 1 : 0.2), in: .rect(cornerRadius: 14))
            }
        }
    }
}

/// Where a figure sits on a plate. The app's own picture of the workout comes
/// first. The renders that ship with the widget differ in framing, so every
/// group names the point that has to stay in view.
enum FigureArt {
    struct Placed {
        let image: Image
        let frame: CGRect
        /// Where the figure starts to fade behind the text.
        var fade: CGFloat = 0.5
        var glows = false
    }

    static func portrait(_ plan: TodayPlan, in size: CGSize) -> Placed {
        if let figure = plan.figure, let image = Image(artwork: figure.portrait) {
            let side: CGFloat = 366
            return Placed(image: image, frame: CGRect(x: (size.width - side) / 2, y: 28, width: side, height: side), fade: 0.6)
        }
        return Placed(image: Image(portrait(plan.group)), frame: portraitFrame(plan.group, in: size),
                      fade: isLow(plan.group) ? 0.7 : 0.56, glows: true)
    }

    static func close(_ plan: TodayPlan, width: CGFloat, focus: CGPoint) -> Placed {
        if let figure = plan.figure, let image = Image(artwork: figure.close) {
            return Placed(image: image, frame: CGRect(x: focus.x - width * 0.5, y: focus.y - width * 0.43, width: width, height: width))
        }
        return Placed(image: Image(close(plan.group)), frame: closeFrame(plan.group, width: width, focus: focus), glows: true)
    }

    static func portrait(_ group: String?) -> String {
        "Body/" + (group ?? "Rest")
    }

    static func close(_ group: String?) -> String {
        group.map { "Body/\($0)Close" } ?? "Body/Rest"
    }

    /// Abdominals and thighs sit low on the plate, so the fade starts later.
    static func isLow(_ group: String?) -> Bool {
        group == "Core" || group == "Legs"
    }

    static func portraitFrame(_ group: String?, in size: CGSize) -> CGRect {
        let y: CGFloat = switch group {
        case "Legs": 4
        case "Core": 7
        case "Arms": 30
        default: 52
        }
        let width: CGFloat = 364
        return CGRect(x: (size.width - width) / 2, y: y, width: width, height: width * 1260 / 1080)
    }

    static func closeFrame(_ group: String?, width: CGFloat, focus: CGPoint) -> CGRect {
        guard let group else {
            let width = width * 1.02
            return CGRect(x: focus.x - width * 0.5, y: focus.y - width * 0.54, width: width, height: width * 1260 / 1080)
        }
        let point = switch group {
        case "Back": CGPoint(x: 0.42, y: 0.42)
        case "Shoulders": CGPoint(x: 0.62, y: 0.47)
        case "Arms": CGPoint(x: 0.6, y: 0.38)
        case "Core": CGPoint(x: 0.45, y: 0.4)
        case "Legs": CGPoint(x: 0.48, y: 0.4)
        default: CGPoint(x: 0.5, y: 0.42)
        }
        return CGRect(x: focus.x - width * point.x, y: focus.y - width * point.y, width: width, height: width)
    }
}
