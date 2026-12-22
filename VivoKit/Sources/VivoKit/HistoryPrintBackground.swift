#if canImport(UIKit)
    import SwiftUI

    public struct HistoryPrintBackground: View {
        @Environment(\.colorSchemeContrast) private var contrast

        public init() {}

        public var body: some View {
            ZStack {
                LinearGradient(stops: [
                    .init(color: Color(red: 0.86, green: 0.47, blue: 0.02), location: 0),
                    .init(color: Color(red: 0.85, green: 0.42, blue: 0.02), location: 0.55),
                    .init(color: Color(red: contrast == .increased ? 0.96 : 0.82, green: 0.34, blue: 0.02), location: 0.95),
                    .init(color: Color(red: 0.50, green: 0.14, blue: 0.02), location: 1),
                ], startPoint: .top, endPoint: .bottom)
                EllipticalGradient(colors: [Color(red: 1, green: 0.77, blue: 0.10), .clear],
                                   center: .top, endRadiusFraction: 0.74)
                PrintGrain()
            }
        }
    }

    public struct PrintGrain: View {
        public init() {}

        public var body: some View {
            Image(uiImage: Self.grain)
                .resizable(resizingMode: .tile)
                .opacity(0.08)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }

        private static let grain = UIGraphicsImageRenderer(size: CGSize(width: 64, height: 64)).image { renderer in
            for x in 0 ..< 64 {
                for y in 0 ..< 64 {
                    UIColor(white: 0, alpha: .random(in: 0 ... 1)).setFill()
                    renderer.fill(CGRect(x: x, y: y, width: 1, height: 1))
                }
            }
        }
    }

#endif
