//
//  DevelopmentScale.swift
//  vivobody
//
//  A reference scale below the model and a spectrum of the logged muscles in its detail sheet.
//

import SwiftUI
import VivoKit

extension MuscleMapChannels {
    func developmentColor(in scheme: ColorScheme) -> Color {
        let rgb = MuscleColor.rgb(for: self, theme: scheme == .dark ? .dark : .light)
        return Color(red: rgb.red, green: rgb.green, blue: rgb.blue)
    }
}

struct DevelopmentScale: View {
    let usesAccessibilityLayout: Bool

    private let bands = MuscleDevelopmentBand.allCases.filter { $0 != .noData }

    var body: some View {
        HStack(alignment: .top, spacing: Space.md) {
            VStack(spacing: Space.xs) {
                DevelopmentRibbon(source: .band(.noData))
                    .frame(minWidth: 58)
                Text(MuscleDevelopmentBand.noData.displayName)
                    .fixedSize()
            }
            .fixedSize(horizontal: true, vertical: false)

            VStack(spacing: Space.xs) {
                HStack(spacing: Space.xs) {
                    ForEach(bands, id: \.rawValue) { band in
                        DevelopmentRibbon(source: .band(band))
                    }
                }
                if usesAccessibilityLayout {
                    HStack {
                        Text(MuscleDevelopmentBand.low.displayName)
                        Spacer()
                        Text(MuscleDevelopmentBand.high.displayName)
                    }
                } else {
                    HStack(spacing: Space.xs) {
                        ForEach(bands, id: \.rawValue) { band in
                            Text(band.displayName)
                                .lineLimit(1)
                                .minimumScaleFactor(0.75)
                                .frame(maxWidth: .infinity)
                        }
                    }
                }
            }
        }
        .font(.caption)
        .foregroundStyle(Ink.secondary)
    }
}

struct DevelopmentRibbon: View {
    enum Source {
        case band(MuscleDevelopmentBand)
        case distribution([MuscleMapChannels])
    }

    let source: Source
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast

    private var rows: Int {
        switch source {
        case .band: 1
        case .distribution: 4
        }
    }

    private func samples(width: CGFloat) -> [MuscleMapChannels] {
        switch source {
        case let .distribution(channels):
            return channels
        case let .band(band):
            let count = max(2, Int(width / 4))
            let span = 1 / Double(MuscleDevelopmentBand.allCases.count - 1)
            return (0 ..< count).map { index in
                guard band != .noData else { return .noData }
                let position = Double(index) / Double(count - 1)
                return MuscleMapChannels(intensity: band.representativeIntensity + span * (position - 0.5))
            }
        }
    }

    var body: some View {
        Canvas { context, size in
            let channels = samples(width: size.width)
            guard !channels.isEmpty else { return }
            // The reference is sampled at a fixed pitch. The report uses one column
            // per muscle so each band's share of the display is its actual count.
            let pitch = size.width / CGFloat(channels.count)
            let spacing = size.height / CGFloat(2 * rows + 1)
            let radius = min(pitch, spacing) * 0.44
            for (index, channel) in channels.enumerated() {
                let color = channel.developmentColor(in: scheme)
                let x = pitch * (CGFloat(index) + 0.5)
                if channel.baseline == .noData {
                    let ring = CGRect(x: x - radius, y: size.height / 2 - radius, width: 2 * radius, height: 2 * radius)
                    context.stroke(Path(ellipseIn: ring.insetBy(dx: 0.45, dy: 0.45)), with: .color(color), lineWidth: contrast == .increased ? 1.4 : 1)
                    continue
                }
                let intensity = CGFloat(channel.intensity)
                for row in -rows ... rows {
                    let distance = CGFloat(abs(row)) / CGFloat(rows)
                    let falloff = rows == 1 ? 0.72 - 0.56 * intensity : 1.24 - intensity
                    let r = radius * (0.75 + 0.25 * intensity) * max(0.12, 1 - distance * falloff)
                    let y = size.height / 2 + spacing * CGFloat(row)
                    let dot = CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r)
                    context.fill(Path(ellipseIn: dot), with: .color(color))
                }
            }
        }
        .frame(height: rows == 1 ? 13 : 42)
        .accessibilityHidden(true)
    }
}
