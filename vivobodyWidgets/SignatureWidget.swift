//
//  SignatureWidget.swift
//  vivobodyWidgets
//
//  The Training Signature widget — small family only. Lets the
//  all-time training-identity mark fill the tile without duplicating
//  the labels and supporting reads owned by Insights.
//

import SwiftUI
import VivoKit
import WidgetKit

struct SignatureWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(
            kind: WidgetShared.signatureKind,
            provider: SnapshotProvider(
                key: WidgetShared.signatureSnapshotKey,
                galleryPlaceholder: SignatureSnapshot.placeholder,
                empty: SignatureSnapshot.empty,
                refreshInterval: 24 * 60 * 60
            )
        ) { entry in
            SignatureWidgetView(snapshot: entry.snapshot)
        }
        .configurationDisplayName("Training Shape")
        .description("Your all-time training distribution as a six-petal mark.")
        .supportedFamilies([.systemSmall])
        .contentMarginsDisabled()
    }
}

struct SignatureWidgetView: View {
    let snapshot: SignatureSnapshot

    var body: some View {
        VStack(spacing: Space.xs) {
            WidgetCardHeader(title: "Shape", timeframe: "All time")
            if snapshot.hasSignature {
                SignatureEmblem(snapshot: snapshot)
                if let lead = snapshot.petals.first(where: { $0.group == snapshot.dominantGroup }) {
                    Text("\(lead.group) / \(lead.volumeShare.formatted(.percent.precision(.fractionLength(0))))")
                        .notation()
                        .accessibilityHidden(true)
                }
            } else {
                Text(snapshot.verdictLine.uppercased())
                    .font(.headline.bold())
                    .minimumScaleFactor(0.75)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            }
        }
        .foregroundStyle(Ink.primary)
        .padding(15)
        .widgetURL(URL(string: "vivobody://insights"))
        .widgetBackground()
    }
}

struct SignatureEmblem: View {
    let snapshot: SignatureSnapshot
    @Environment(\.widgetRenderingMode) private var renderingMode

    var body: some View {
        Canvas { context, size in
            let radius = min(size.width, size.height) / 2
            context.translateBy(x: size.width / 2, y: size.height / 2)
            for fraction in [0.5, 0.98] {
                let r = radius * fraction
                let ring = Path(ellipseIn: CGRect(x: -r, y: -r, width: 2 * r, height: 2 * r))
                context.stroke(ring, with: .color(.white.opacity(0.45)), style: StrokeStyle(lineWidth: 1, dash: [1, 3]))
            }
            for (index, petal) in snapshot.petals.enumerated() {
                var layer = context
                layer.rotate(by: .radians(2 * .pi * Double(index) / Double(snapshot.petals.count) - .pi / 2))
                let length = radius * SignatureEmblemTuning.reachFraction(volumeShare: petal.volumeShare)
                let width = SignatureEmblemTuning.halfWidth(volumeShare: petal.volumeShare, length: length, radius: radius)
                let shape = SignatureEmblemTuning.petalShape(length: length, halfWidth: width)
                let dominant = petal.group == snapshot.dominantGroup
                let ink = renderingMode == .fullColor ? Tint.primary : Color.white
                layer.fill(shape.outline, with: .color(ink.opacity(dominant ? 1 : 0.18)))
                for step in 1 ... 5 {
                    let scale = CGFloat(step) / 5
                    let contour = shape.outline.applying(.init(scaleX: scale, y: scale))
                    layer.stroke(contour, with: .color(dominant ? .black : ink), lineWidth: 0.8)
                }
            }
        }
        .widgetAccentable()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilitySummary)
    }

    private var accessibilitySummary: String {
        let shares = snapshot.petals.map { petal in
            "\(petal.group) \(Int((petal.volumeShare * 100).rounded())) percent"
        }.joined(separator: ", ")
        return "Training shape. All-time distribution: \(shares). \(snapshot.verdictLine)"
    }
}
