//
//  InstrumentReadout.swift
//  vivobody
//
//  Measurement glyphs use a common cap height and a fixed clock pitch to keep the colon still.
//

import SwiftUI
import VivoKit

struct InstrumentReadout: View {
    enum Role {
        case load, count, timer, journal
    }

    let value: String
    let role: Role
    let height: CGFloat
    let limit: CGFloat

    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        if !value.isEmpty, value.allSatisfy({ "0123456789.:,".contains($0) }) {
            let width = designWidth
            Canvas { context, size in
                let ratio = min(size.width / width, size.height / (value.contains(",") ? 108 : 100))
                context.translateBy(x: (size.width - width * ratio) / 2, y: role == .timer ? (size.height - 100 * ratio) / 2 : 0)
                context.scaleBy(x: ratio, y: ratio)
                var fraction = false
                for symbol in value {
                    switch symbol {
                    case ":":
                        for y in [25, 71] {
                            context.fill(Path(roundedRect: CGRect(x: 3, y: y, width: 10, height: 10), cornerRadius: 3), with: .foreground)
                        }
                    case ".", ",":
                        context.fill(Path(ellipseIn: CGRect(x: -3, y: 89, width: 10, height: 10)), with: .foreground)
                        if symbol == "," {
                            var tail = Path()
                            tail.move(to: CGPoint(x: 5, y: 95))
                            tail.addLine(to: CGPoint(x: -1, y: 105))
                            context.stroke(tail, with: .foreground, lineWidth: 4)
                        }
                    default:
                        if let digit = symbol.wholeNumberValue {
                            var glyph = context
                            if fraction {
                                glyph.translateBy(x: 0, y: 38)
                                glyph.scaleBy(x: 0.62, y: 0.62)
                            }
                            let weight: CGFloat = fraction ? 9.2 : role == .load ? 7.1 : 7.7
                            glyph.stroke(Self.digits[digit], with: .foreground,
                                         style: StrokeStyle(lineWidth: weight + (contrast == .increased ? 1.5 : 0), lineJoin: .round))
                        }
                    }
                    context.translateBy(x: advance(symbol, fraction: &fraction), y: 0)
                }
            }
            .frame(idealWidth: min(limit, width * height / 100), maxWidth: min(limit, width * height / 100))
            .frame(height: min(height, 100 * limit / width))
            .accessibilityLabel(value)
        } else {
            Text(value)
                .font(.system(size: height, weight: .regular))
                .lineLimit(1)
                .minimumScaleFactor(0.3)
                .frame(maxWidth: limit, alignment: .leading)
        }
    }

    private var designWidth: CGFloat {
        var fraction = false
        var width: CGFloat = 0
        for symbol in value {
            width += advance(symbol, fraction: &fraction)
        }
        return max(1, width - (fraction ? 6.2 : 10))
    }

    private func advance(_ symbol: Character, fraction: inout Bool) -> CGFloat {
        switch symbol {
        case ":": return 26
        case ".", ",":
            // Receipt strings can contain localized thousands separators.
            fraction = role != .journal
            return 13
        default:
            // The timer keeps a fixed pitch so the colon never shifts between ticks.
            return (symbol == "1" && role != .timer ? 57 : 70) * (fraction ? 0.62 : 1)
        }
    }

    private static let digits: [Path] = [
        Path { p in
            p.move(to: .init(x: 55, y: 61))
            p.addLine(to: .init(x: 55, y: 39))
            p.addCurve(to: .init(x: 30, y: 4), control1: .init(x: 55, y: 11), control2: .init(x: 49, y: 4))
            p.addCurve(to: .init(x: 5, y: 39), control1: .init(x: 11, y: 4), control2: .init(x: 5, y: 11))
            p.addLine(to: .init(x: 5, y: 61))
            p.addCurve(to: .init(x: 30, y: 96), control1: .init(x: 5, y: 89), control2: .init(x: 11, y: 96))
            p.addCurve(to: .init(x: 55, y: 61), control1: .init(x: 49, y: 96), control2: .init(x: 55, y: 89))
            p.closeSubpath()
        },
        Path { p in
            p.move(to: .init(x: 6, y: 23))
            p.addLine(to: .init(x: 33, y: 5))
            p.addLine(to: .init(x: 37, y: 5))
            p.addLine(to: .init(x: 37, y: 99))
        },
        Path { p in
            p.move(to: .init(x: 5, y: 30))
            p.addLine(to: .init(x: 5, y: 27))
            p.addQuadCurve(to: .init(x: 30, y: 4), control: .init(x: 5, y: 4))
            p.addCurve(to: .init(x: 55, y: 26), control1: .init(x: 49, y: 4), control2: .init(x: 55, y: 12))
            p.addCurve(to: .init(x: 42, y: 51), control1: .init(x: 55, y: 36), control2: .init(x: 51, y: 42))
            p.addLine(to: .init(x: 11, y: 83))
            p.addQuadCurve(to: .init(x: 5, y: 95), control: .init(x: 5, y: 89))
            p.addLine(to: .init(x: 59, y: 95))
        },
        Path { p in
            p.move(to: .init(x: 5, y: 25))
            p.addCurve(to: .init(x: 30, y: 4), control1: .init(x: 6, y: 10), control2: .init(x: 14, y: 4))
            p.addQuadCurve(to: .init(x: 54, y: 26), control: .init(x: 54, y: 4))
            p.addCurve(to: .init(x: 31, y: 48), control1: .init(x: 54, y: 41), control2: .init(x: 47, y: 48))
            p.addLine(to: .init(x: 21, y: 48))
            p.move(to: .init(x: 31, y: 48))
            p.addCurve(to: .init(x: 56, y: 72), control1: .init(x: 48, y: 48), control2: .init(x: 56, y: 55))
            p.addQuadCurve(to: .init(x: 30, y: 96), control: .init(x: 56, y: 96))
            p.addCurve(to: .init(x: 4, y: 74), control1: .init(x: 12, y: 96), control2: .init(x: 5, y: 90))
        },
        Path { p in
            p.move(to: .init(x: 45, y: 99))
            p.addLine(to: .init(x: 45, y: 5))
            p.addLine(to: .init(x: 40, y: 5))
            p.addLine(to: .init(x: 4, y: 66))
            p.addLine(to: .init(x: 4, y: 70))
            p.addLine(to: .init(x: 61, y: 70))
        },
        Path { p in
            p.move(to: .init(x: 56, y: 5))
            p.addLine(to: .init(x: 9, y: 5))
            p.addLine(to: .init(x: 7, y: 46))
            p.addLine(to: .init(x: 10, y: 46))
            p.addQuadCurve(to: .init(x: 31, y: 39), control: .init(x: 16, y: 39))
            p.addCurve(to: .init(x: 55, y: 67), control1: .init(x: 49, y: 39), control2: .init(x: 55, y: 48))
            p.addCurve(to: .init(x: 30, y: 96), control1: .init(x: 55, y: 86), control2: .init(x: 49, y: 96))
            p.addQuadCurve(to: .init(x: 5, y: 74), control: .init(x: 6, y: 96))
        },
        Path { p in
            p.move(to: .init(x: 54, y: 24))
            p.addQuadCurve(to: .init(x: 31, y: 4), control: .init(x: 53, y: 4))
            p.addCurve(to: .init(x: 5, y: 40), control1: .init(x: 12, y: 4), control2: .init(x: 5, y: 13))
            p.addLine(to: .init(x: 5, y: 65))
            p.addCurve(to: .init(x: 30, y: 96), control1: .init(x: 5, y: 87), control2: .init(x: 11, y: 96))
            p.addCurve(to: .init(x: 55, y: 68), control1: .init(x: 49, y: 96), control2: .init(x: 55, y: 87))
            p.addCurve(to: .init(x: 31, y: 41), control1: .init(x: 55, y: 49), control2: .init(x: 49, y: 41))
            p.addCurve(to: .init(x: 5, y: 64), control1: .init(x: 14, y: 41), control2: .init(x: 6, y: 49))
        },
        Path { p in
            p.move(to: .init(x: 1, y: 5))
            p.addLine(to: .init(x: 56, y: 5))
            p.addLine(to: .init(x: 56, y: 9))
            p.addLine(to: .init(x: 19, y: 98))
        },
        Path { p in
            p.move(to: .init(x: 30, y: 48))
            p.addCurve(to: .init(x: 7, y: 26), control1: .init(x: 13, y: 48), control2: .init(x: 7, y: 42))
            p.addQuadCurve(to: .init(x: 30, y: 4), control: .init(x: 7, y: 4))
            p.addQuadCurve(to: .init(x: 53, y: 26), control: .init(x: 53, y: 4))
            p.addCurve(to: .init(x: 30, y: 48), control1: .init(x: 53, y: 42), control2: .init(x: 47, y: 48))
            p.addCurve(to: .init(x: 5, y: 72), control1: .init(x: 11, y: 48), control2: .init(x: 5, y: 56))
            p.addQuadCurve(to: .init(x: 30, y: 96), control: .init(x: 5, y: 96))
            p.addQuadCurve(to: .init(x: 55, y: 72), control: .init(x: 55, y: 96))
            p.addCurve(to: .init(x: 30, y: 48), control1: .init(x: 55, y: 56), control2: .init(x: 49, y: 48))
            p.closeSubpath()
        },
        Path { p in
            p.move(to: .init(x: 6, y: 76))
            p.addQuadCurve(to: .init(x: 29, y: 96), control: .init(x: 7, y: 96))
            p.addCurve(to: .init(x: 55, y: 60), control1: .init(x: 48, y: 96), control2: .init(x: 55, y: 87))
            p.addLine(to: .init(x: 55, y: 35))
            p.addCurve(to: .init(x: 30, y: 4), control1: .init(x: 55, y: 13), control2: .init(x: 49, y: 4))
            p.addCurve(to: .init(x: 5, y: 32), control1: .init(x: 11, y: 4), control2: .init(x: 5, y: 13))
            p.addCurve(to: .init(x: 29, y: 59), control1: .init(x: 5, y: 51), control2: .init(x: 11, y: 59))
            p.addCurve(to: .init(x: 55, y: 36), control1: .init(x: 46, y: 59), control2: .init(x: 54, y: 51))
        },
    ]
}
