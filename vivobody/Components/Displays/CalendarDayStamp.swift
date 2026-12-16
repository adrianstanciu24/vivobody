//
//  CalendarDayStamp.swift
//  vivobody
//
//  Training and today can coincide: the halftone edge stays visible outside the amber center.
//

import SwiftUI

struct CalendarDayStamp: View {
    let trained: Bool
    let isToday: Bool
    let ink: Color

    static let amber = Color(red: 0.92, green: 0.62, blue: 0.06)

    var body: some View {
        ZStack {
            if trained {
                Canvas { context, size in
                    let radius = min(size.width, size.height) / 2
                    guard radius > 0 else { return }
                    context.translateBy(x: size.width / 2, y: size.height / 2)
                    context.rotate(by: .degrees(-18))
                    var dots = Path()
                    for column in -6 ... 6 {
                        for row in -6 ... 6 {
                            let x = CGFloat(column) * radius / 6
                            let y = CGFloat(row) * radius / 6
                            let distance = hypot(x, y) / radius
                            guard distance <= 1, distance > 0.64 else { continue }
                            let r = radius * (0.047 + (1 - distance) * 0.19)
                            dots.addEllipse(in: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r))
                        }
                    }
                    context.fill(dots, with: .color(ink))
                }
            }
            if trained || isToday {
                Circle().fill(isToday ? Self.amber : ink).scaleEffect(0.73)
            }
        }
        .accessibilityHidden(true)
    }
}
