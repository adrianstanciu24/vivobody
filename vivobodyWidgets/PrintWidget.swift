//
//  PrintWidget.swift
//  vivobody
//
//  The training print from Me, with the number of workouts that formed it.
//

import SwiftUI
import VivoKit
import WidgetKit

struct PrintWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetShared.printKind, provider: boardProvider) { entry in
            PrintView(lifetime: entry.snapshot.lifetime)
                .widgetURL(URL(string: "vivobody://me"))
        }
        .configurationDisplayName("Training Print")
        .description("Your own print. It grows with every workout.")
        .supportedFamilies([.systemSmall])
        .contentMarginsDisabled()
    }
}

struct PrintView: View {
    let lifetime: TrainingBoard.Lifetime?

    private var line: String {
        guard let lifetime else { return String(localized: "workouts so far") }
        let year = lifetime.since.formatted(.dateTime.year())
        return lifetime.workouts == 1 ? String(localized: "workout since \(year)") : String(localized: "workouts since \(year)")
    }

    var body: some View {
        WidgetPlate(design: .smallPlate) { plate in
            ZStack(alignment: .topLeading) {
                if let lifetime, let name = lifetime.print, let image = Image(artwork: name) {
                    image.resizable()
                        .widgetAccentedRenderingMode(.desaturated)
                        .frame(width: 196, height: 196)
                        .rotationEffect(.degrees(lifetime.angle))
                        .offset(x: 0, y: -22)
                        .dissolves(.top, .bottom, from: 0.34, to: 0.85, floor: 0.08, in: plate.size)
                        .accessibilityHidden(true)
                }
                PressType(text: (lifetime?.workouts ?? 0).formatted(), size: 58, width: plate.size.width - 28, origin: CGPoint(x: 12, y: plate.size.height - 42))
                    .foregroundStyle(Ink.studio).widgetAccentable()
                Text(line).font(plate.label(13)).foregroundStyle(Ink.studio).pinned(.bottomLeading, x: 15)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(lifetime?.workouts ?? 0) \(line)")
        } background: {
            Color.black
        }
    }
}
