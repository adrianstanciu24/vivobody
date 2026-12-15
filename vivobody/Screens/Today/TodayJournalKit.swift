//
//  TodayJournalKit.swift
//  vivobody
//
//  The journal uses the stage's calibration marks as section boundaries,
//  leaving the page itself as the surface for the workout data.
//

import SwiftUI
import VivoKit

struct JournalHeading: View {
    let title: String
    let trailing: String?
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Space.sm))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: Space.sm))
        VStack(alignment: .leading, spacing: Space.md) {
            HStack(spacing: 0) {
                Rectangle().fill(Tint.primary).frame(width: 24, height: 2)
                Rectangle().fill(Ink.tertiary.opacity(0.48)).frame(height: 0.6)
            }
            .accessibilityHidden(true)

            layout {
                Text(title)
                    .font(.system(.headline, weight: .medium))
                    .foregroundStyle(Ink.primary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                    .layoutPriority(1)
                if !typeSize.isAccessibilitySize {
                    Spacer(minLength: 0)
                }
                if let trailing {
                    Text(trailing)
                        .instrumentCaption()
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}

struct JournalSetTape: View {
    let groups: [Int]

    var body: some View {
        Canvas { context, size in
            let exercises = groups.filter { $0 > 0 }
            let count = exercises.reduce(0, +)
            guard count > 0 else { return }
            // Allocate a wider gap only between exercises. Each completed
            // set gets the same ink regardless of its position in the set list.
            let gap = min(6, size.width / CGFloat(count + exercises.count) * 0.5)
            let pitch = (size.width - gap * CGFloat(exercises.count - 1)) / CGFloat(count)
            let inset = min(1.5, pitch * 0.12)
            var x: CGFloat = 0
            for group in exercises {
                for _ in 0 ..< group {
                    let rect = CGRect(x: x, y: 0, width: pitch - inset, height: size.height)
                    context.fill(Path(rect), with: .color(Tint.primary))
                    x += pitch
                }
                x += gap
            }
        }
        .frame(height: 4)
        .accessibilityHidden(true)
    }
}
