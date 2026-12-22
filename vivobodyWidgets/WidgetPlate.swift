//
//  WidgetPlate.swift
//  vivobody
//
//  Printed plates for the Home Screen: a design-sized canvas, display type placed by
//  its baseline, and the surfaces behind them.
//

import SwiftUI
import VivoKit
import WidgetKit

/// Lays a widget out in the units it was designed in and scales the result, so
/// type and artwork keep their relationship on every device size.
struct WidgetPlate<Content: View, Background: View>: View {
    let design: CGSize
    @ViewBuilder let content: (PlateContext) -> Content
    @ViewBuilder let background: Background

    @Environment(\.widgetRenderingMode) private var mode
    @Environment(\.showsWidgetContainerBackground) private var showsBackground
    @ScaledMetric(relativeTo: .footnote) private var type: CGFloat = 1

    var body: some View {
        GeometryReader { proxy in
            let scale = min(proxy.size.width / design.width, proxy.size.height / design.height)
            let size = CGSize(width: proxy.size.width / scale, height: proxy.size.height / scale)
            content(PlateContext(size: size,
                                 printed: mode == .fullColor && showsBackground,
                                 fullColor: mode == .fullColor,
                                 type: min(max(type, 0.95), 1.2)))
                .frame(width: size.width, height: size.height, alignment: .topLeading)
                .clipped()
                .scaleEffect(scale, anchor: .topLeading)
        }
        .environment(\.colorScheme, .dark)
        .containerBackground(for: .widget) { background }
    }
}

extension CGSize {
    static let smallPlate = CGSize(width: 170, height: 170)
    static let mediumPlate = CGSize(width: 364, height: 170)
    static let largePlate = CGSize(width: 364, height: 382)
}

struct PlateContext {
    let size: CGSize
    /// The widget's own background is on screen. Tinted Home Screens and
    /// StandBy remove it, so black ink would disappear there.
    let printed: Bool
    let fullColor: Bool
    let type: CGFloat

    var ink: Color {
        printed ? .black : Ink.studio
    }

    func label(_ size: CGFloat, _ weight: Font.Weight = .medium) -> Font {
        .system(size: size * type, weight: weight)
    }

    var mono: Font {
        .system(size: 11 * type, weight: .medium, design: .monospaced)
    }
}

/// Display type set by its baseline and shrunk only when it would not fit.
struct PressType: View {
    let text: String
    let size: CGFloat
    let width: CGFloat
    let origin: CGPoint
    var tracking: CGFloat = -0.06
    var design: Font.Design = .default
    var hangsFromCaps = false
    var centered = false

    var body: some View {
        let natural = Self.metrics(text, size: size, tracking: tracking, rounded: design == .rounded)
        let fitted = size * min(1, width / natural.width)
        let ratio = fitted / size
        let baseline = hangsFromCaps ? origin.y + natural.caps * ratio : origin.y
        Text(text)
            .font(.system(size: fitted, weight: .bold, design: design))
            .tracking(fitted * tracking)
            .lineLimit(1)
            .fixedSize()
            .frame(width: centered ? width : nil)
            .offset(x: origin.x, y: baseline - natural.ascender * ratio)
    }

    private static func metrics(_ text: String, size: CGFloat, tracking: CGFloat, rounded: Bool) -> (width: CGFloat, caps: CGFloat, ascender: CGFloat) {
        var font = UIFont.systemFont(ofSize: size, weight: .bold)
        if rounded, let descriptor = font.fontDescriptor.withDesign(.rounded) {
            font = UIFont(descriptor: descriptor, size: size)
        }
        let width = NSAttributedString(string: text, attributes: [.font: font, .kern: size * tracking]).size().width
        return (max(width, 1), font.capHeight, font.ascender)
    }
}

/// A muscle group's name, the largest word on a plate.
struct MuscleWord: View {
    let text: String
    let size: CGFloat
    let width: CGFloat
    let origin: CGPoint
    var hangsFromCaps = false
    var centered = false

    var body: some View {
        PressType(text: text.uppercased(), size: size, width: width, origin: origin, tracking: -0.035,
                  design: .rounded, hangsFromCaps: hangsFromCaps, centered: centered)
            .foregroundStyle(Ink.studio)
            .widgetAccentable()
    }
}

/// Artwork placed in plate units. Tinted Home Screens keep it as a gray image.
struct PlateImage: View {
    let image: Image
    let frame: CGRect
    var opacity = 1.0
    /// Lifts the lit muscles off the graphite, for plates seen at arm's length.
    var glows = false
    @Environment(\.widgetRenderingMode) private var mode

    init(_ name: String, frame: CGRect, opacity: Double = 1, glows: Bool = false) {
        self.init(image: Image(name), frame: frame, opacity: opacity, glows: glows)
    }

    init(image: Image, frame: CGRect, opacity: Double = 1, glows: Bool = false) {
        self.image = image
        self.frame = frame
        self.opacity = opacity
        self.glows = glows
    }

    var body: some View {
        let lifts = glows && mode == .fullColor
        image.resizable()
            .widgetAccentedRenderingMode(.desaturated)
            .frame(width: frame.width, height: frame.height)
            .saturation(lifts ? 1.2 : 1).contrast(lifts ? 1.18 : 1).brightness(lifts ? 0.045 : 0)
            .opacity(opacity)
            .offset(x: frame.minX, y: frame.minY)
            .accessibilityHidden(true)
    }
}

extension View {
    /// Pins a line of type to an edge of the plate.
    func pinned(_ alignment: Alignment, x: CGFloat = 16, y: CGFloat = 14) -> some View {
        lineLimit(1).minimumScaleFactor(0.7)
            .padding(.horizontal, x).padding(.vertical, y)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: alignment)
    }

    /// Fades artwork out instead of covering it, which also works when the
    /// widget has no background.
    func dissolves(_ start: UnitPoint, _ end: UnitPoint, from: CGFloat, to: CGFloat, floor: Double = 0, in size: CGSize) -> some View {
        frame(width: size.width, height: size.height, alignment: .topLeading)
            .mask {
                LinearGradient(stops: [.init(color: .black, location: from), .init(color: .black.opacity(floor), location: to)],
                               startPoint: start, endPoint: end)
            }
    }
}

// MARK: - Surfaces

/// Studio gray that falls to black under the text.
struct StudioBackdrop: View {
    var from: CGFloat = 0.38
    var to: CGFloat = 0.84

    var body: some View {
        ZStack {
            EllipticalGradient(stops: [
                .init(color: Color(white: 0.445), location: 0),
                .init(color: Color(white: 0.3), location: 0.55),
                .init(color: Color(white: 0.115), location: 1),
            ], center: UnitPoint(x: 0.52, y: 0.32), endRadiusFraction: 0.75)
            LinearGradient(stops: [.init(color: .clear, location: from), .init(color: .black.opacity(0.94), location: to), .init(color: .black, location: 1)],
                           startPoint: .top, endPoint: .bottom)
        }
    }
}

/// Four flat inks, one step hotter each time.
struct SignalBands: View {
    private static let inks = [
        Color(red: 0.941, green: 0.549, blue: 0.102), Color(red: 0.933, green: 0.478, blue: 0.063),
        Color(red: 0.914, green: 0.384, blue: 0.043), Color(red: 0.878, green: 0.298, blue: 0.024),
    ]

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Self.inks.indices, id: \.self) { Self.inks[$0] }
        }
        .overlay { PrintGrain() }
    }
}
