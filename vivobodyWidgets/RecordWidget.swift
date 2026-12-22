//
//  RecordWidget.swift
//  vivobody
//
//  The latest personal record. The plate turns amber on the day it was set.
//

import SwiftUI
import VivoKit
import WidgetKit

struct RecordWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetShared.recordKind, provider: boardProvider) { entry in
            RecordView(record: entry.snapshot.record, date: entry.date)
                .widgetURL(URL(string: "vivobody://me"))
        }
        .configurationDisplayName("Latest Record")
        .description("Your most recent personal record. It turns amber on the day you set it.")
        .supportedFamilies([.systemSmall])
        .contentMarginsDisabled()
    }
}

struct RecordView: View {
    let record: TrainingBoard.Record?
    let date: Date

    private var isNew: Bool {
        record.map { Calendar.current.isDate($0.date, inSameDayAs: date) } ?? false
    }

    var body: some View {
        WidgetPlate(design: .smallPlate) { plate in
            Group {
                if let record, isNew {
                    fresh(record, plate)
                } else {
                    kept(plate)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(record.map { "Record: \($0.name), \($0.value) \($0.detail)" } ?? "No records yet")
        } background: {
            if isNew {
                HistoryPrintBackground()
            } else {
                Color.black
            }
        }
    }

    private func kept(_ plate: PlateContext) -> some View {
        ZStack(alignment: .topLeading) {
            ZStack(alignment: .topLeading) {
                Halftone(center: CGPoint(x: 92, y: 58), radii: CGSize(width: 82, height: 66))
                    .fill(Color(white: 0.27))
                if let still = record?.still, let image = Image(artwork: still) {
                    PlateImage(image: image, frame: CGRect(x: 26, y: -6, width: 132, height: 132))
                }
            }
            .dissolves(.top, .bottom, from: 0.45, to: 0.78, floor: 0.06, in: plate.size)
            PressType(text: record?.value ?? "PR", size: 62, width: record == nil ? 140 : 108, origin: CGPoint(x: 11, y: plate.size.height - 41))
                .foregroundStyle(Ink.studio).widgetAccentable()
            if let record {
                Text(record.detail).font(plate.label(14, .semibold)).foregroundStyle(Tint.primary)
                    .frame(maxWidth: 48, alignment: .trailing)
                    .pinned(.bottomTrailing, x: 14, y: 37)
            }
            Text(record?.name ?? String(localized: "No records yet"))
                .font(plate.label(14)).tracking(-0.3).foregroundStyle(Ink.studio)
                .pinned(.bottomLeading, x: 15)
        }
    }

    private func fresh(_ record: TrainingBoard.Record, _ plate: PlateContext) -> some View {
        ZStack(alignment: .topLeading) {
            Text(record.name).tracking(-0.3)
                .lineLimit(2).minimumScaleFactor(0.8)
                .padding(.horizontal, 15).padding(.top, 14)
                .frame(maxWidth: .infinity, maxHeight: 50, alignment: .topLeading)
            PressType(text: record.value, size: 91, width: plate.size.width - 20, origin: CGPoint(x: 7, y: 124), tracking: -0.075)
                .widgetAccentable()
            HStack {
                Text(record.detail)
                Spacer(minLength: 4)
                if let gain = record.gain {
                    Text(gain)
                }
            }
            .pinned(.bottomLeading, x: 15)
        }
        .font(plate.label(14, .semibold))
        .foregroundStyle(plate.ink)
    }
}

/// A disc of dots that shrink toward its edge.
private nonisolated struct Halftone: Shape {
    let center: CGPoint
    let radii: CGSize

    func path(in rect: CGRect) -> Path {
        var path = Path()
        for x in stride(from: CGFloat(2), to: rect.width, by: 5) {
            for y in stride(from: CGFloat(0), to: rect.height, by: 5) {
                let distance = hypot((x - center.x) / radii.width, (y - center.y) / radii.height)
                guard distance < 1 else { continue }
                let radius = 2.5 * (1 - distance) + 0.35
                path.addEllipse(in: CGRect(x: x - radius, y: y - radius, width: 2 * radius, height: 2 * radius))
            }
        }
        return path
    }
}

extension Image {
    /// Artwork the app drew for this person, or the gallery's stand-in.
    init?(artwork name: String) {
        if name.hasPrefix(TrainingBoard.sampleArtwork) {
            self.init(name)
        } else if let path = WidgetArtwork.url(name)?.path, let image = UIImage(contentsOfFile: path) {
            self.init(uiImage: image)
        } else {
            return nil
        }
    }
}
