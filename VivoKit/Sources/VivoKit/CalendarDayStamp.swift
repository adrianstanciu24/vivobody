//
//  CalendarDayStamp.swift
//  vivobody
//
//  Training and today can coincide: the halftone edge stays visible outside the amber center.
//

#if canImport(UIKit)

    import SwiftUI

    public struct CalendarDayStamp: View {
        private let trained: Bool
        private let isToday: Bool
        private let ink: Color

        public static let amber = Color(red: 0.92, green: 0.62, blue: 0.06)
        /// Radius of the solid center, as a share of the whole stamp.
        public static let core: CGFloat = 0.73

        public init(trained: Bool, isToday: Bool, ink: Color) {
            self.trained = trained
            self.isToday = isToday
            self.ink = ink
        }

        public var body: some View {
            ZStack {
                if trained {
                    Canvas { context, size in
                        context.fill(Self.halftone(center: CGPoint(x: size.width / 2, y: size.height / 2),
                                                   radius: min(size.width, size.height) / 2),
                                     with: .color(ink))
                    }
                }
                if trained || isToday {
                    Circle().fill(isToday ? Self.amber : ink).scaleEffect(Self.core)
                }
            }
            .accessibilityHidden(true)
        }

        /// The dotted rim outside the solid center.
        public static func halftone(center: CGPoint, radius: CGFloat) -> Path {
            var dots = Path()
            guard radius > 0 else { return dots }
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
            return dots.applying(CGAffineTransform(translationX: center.x, y: center.y).rotated(by: -18 * .pi / 180))
        }
    }

#endif
