//
//  SignatureAccessibilitySpectrum.swift
//  vivobody
//
//  Six aligned rails describe the all-time regional distribution.
//

import SwiftUI
import VivoKit

func signatureShareLabel(_ share: Double) -> String {
    guard share > 0 else { return "0%" }
    let percentage = share * 100
    return percentage < 1 ? "<1%" : "\(Int(percentage.rounded()))%"
}

func signatureShareSpokenLabel(_ share: Double) -> String {
    guard share > 0 else { return "0 percent" }
    let percentage = share * 100
    return percentage < 1
        ? "less than 1 percent"
        : "\(Int(percentage.rounded())) percent"
}

struct SignatureAccessibilitySpectrum: View {
    let signature: TrainingSignature
    let selected: MuscleGroup
    let select: (MuscleGroup) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let maximum = max(0.30, signature.petals.map(\.volumeShare).max() ?? 0)
        VStack(spacing: 0) {
            ForEach(signature.petals) { petal in
                let active = petal.group == selected
                let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout())
                Button {
                    select(petal.group)
                } label: {
                    layout {
                        Text(petal.group.displayName)
                            .font(Typography.headline)
                            .frame(width: typeSize.isAccessibilitySize ? nil : 90, alignment: .leading)
                        Canvas { context, size in
                            let fill = size.width * petal.volumeShare / maximum
                            for x in stride(from: CGFloat.zero, to: size.width, by: 4) {
                                let color = x < fill ? (active ? Tint.primary : Ink.studio) : Ink.studio.opacity(0.15)
                                context.fill(Path(CGRect(x: x, y: 6, width: 2, height: 15)), with: .color(color))
                            }
                            let x = size.width * SignatureEmblemTuning.equalShare / maximum
                            var rule = Path()
                            rule.move(to: CGPoint(x: x, y: 0))
                            rule.addLine(to: CGPoint(x: x, y: size.height))
                            context.stroke(rule, with: .color(Ink.studio), style: StrokeStyle(lineWidth: 1, dash: [2, 2]))
                        }
                        .frame(height: 27)
                        .insightTrace()
                        Text(signatureShareLabel(petal.volumeShare))
                            .font(Typography.metricInline)
                            .monospacedDigit()
                            .frame(minWidth: 42, alignment: .trailing)
                    }
                    .foregroundStyle(active ? Tint.primaryText : Ink.studio)
                    .frame(maxWidth: .infinity, minHeight: Space.tapMin, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("insightsRegion-\(petal.group.rawValue)")
                .accessibilityLabel("\(petal.group.displayName), \(signatureShareSpokenLabel(petal.volumeShare))")
                .accessibilityAddTraits(active ? .isSelected : [])
                Divider()
            }
        }
    }
}
