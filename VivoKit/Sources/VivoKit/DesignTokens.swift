//
//  DesignTokens.swift
//  vivobody
//
//  Shared visual tokens for the app and widget extension. Widgets
//  cannot import the app target, so the core colour, opacity, radius,
//  spacing, and typography roles live in a source folder compiled by
//  both targets.
//

#if canImport(UIKit)

    import SwiftUI
    import UIKit

    private nonisolated func adaptiveColor(
        _ standard: UIColor,
        highContrast: UIColor
    ) -> Color {
        Color(UIColor { traits in
            traits.accessibilityContrast == .high ? highContrast : standard
        })
    }

    public enum Tint {
        /// Black foreground content remains legible on the bright filled
        /// controls.
        public static let primary = adaptiveColor(
            UIColor(red: 1.0, green: 0.45, blue: 0.0, alpha: 1.0),
            highContrast: UIColor(red: 1.0, green: 0.52, blue: 0.05, alpha: 1.0)
        )
        public static let primaryText = primary
        public static let primaryDim = adaptiveColor(
            UIColor(red: 1.0, green: 0.45, blue: 0.0, alpha: 0.35),
            highContrast: UIColor(red: 1.0, green: 0.52, blue: 0.05, alpha: 0.55)
        )

        public static let success = primary
        public static let inProgress = primary
        public static let complete = primary
        public static let onAccent = Color.black
        public static let danger = adaptiveColor(
            UIColor(red: 0.96, green: 0.42, blue: 0.42, alpha: 1.0),
            highContrast: UIColor(red: 1.0, green: 0.52, blue: 0.52, alpha: 1.0)
        )
    }

    public enum Ink {
        /// Bone white for display words, figures and primary controls.
        public static let studio = Color(red: 0.96, green: 0.955, blue: 0.935)

        /// The normal-contrast tertiary and quaternary roles clear 4.5:1
        /// against the black background, even at caption sizes. High
        /// Contrast keeps the same hierarchy while increasing separation.
        public static let primary = adaptiveColor(
            .white.withAlphaComponent(0.96),
            highContrast: .white
        )
        public static let secondary = adaptiveColor(
            .white.withAlphaComponent(0.74),
            highContrast: .white.withAlphaComponent(0.88)
        )
        public static let tertiary = adaptiveColor(
            .white.withAlphaComponent(0.58),
            highContrast: .white.withAlphaComponent(0.78)
        )
        public static let quaternary = adaptiveColor(
            .white.withAlphaComponent(0.48),
            highContrast: .white.withAlphaComponent(0.65)
        )
    }

    public enum Opacity {
        public static let strong: Double = 0.85
        public static let emphasis: Double = 0.70
        public static let medium: Double = 0.55
        public static let soft: Double = 0.40
        public static let faint: Double = 0.22
    }

    public enum Radius {
        public static let card: CGFloat = 22
        public static let chip: CGFloat = 14
        public static let small: CGFloat = 10
        public static let pill: CGFloat = 999
    }

    public enum InstrumentBarHeight {
        public static let standard: CGFloat = 24
        public static let micro: CGFloat = 8
    }

    public enum Space {
        public static let xs: CGFloat = 4
        public static let sm: CGFloat = 8
        public static let md: CGFloat = 12
        public static let lg: CGFloat = 16
        public static let xl: CGFloat = 20
        public static let xxl: CGFloat = 24
        public static let gutter: CGFloat = 20
        public static let section: CGFloat = 32
        public static let tapMin: CGFloat = 44
        public static let rowMin: CGFloat = 60
        /// Shared height of the primary actions and the start tiles.
        public static let actionMin: CGFloat = 64
    }

    public enum Surface {
        public static let background = Color.black
        public static let cardTint = adaptiveColor(
            .white.withAlphaComponent(0.055),
            highContrast: .white.withAlphaComponent(0.10)
        )
        public static let cardTintBright = adaptiveColor(
            .white.withAlphaComponent(0.085),
            highContrast: .white.withAlphaComponent(0.15)
        )
        public static let edge = adaptiveColor(
            .white.withAlphaComponent(0.10),
            highContrast: .white.withAlphaComponent(0.24)
        )
        public static let edgeBright = adaptiveColor(
            .white.withAlphaComponent(0.18),
            highContrast: .white.withAlphaComponent(0.34)
        )
    }

    public enum Typography {
        // Hero numerals — intentionally fixed. These are already very large
        // display sizes (40-104 pt) that live inside gesture-first instrument
        // layouts. Scaling them further risks breaking the deliberate spatial
        // relationships. Apple allows capping very large display text.
        public static let bigMetric = Font.system(size: 104, weight: .bold, design: .monospaced)
        public static let metricHero = Font.system(size: 56, weight: .bold, design: .monospaced)
        public static let metricLg = Font.system(size: 40, weight: .bold, design: .monospaced)

        // Scalable numeric tokens — text-style-based so they react to Dynamic Type.
        public static let statValue = Font.system(.title, design: .monospaced, weight: .bold)
        public static let statValueCompact = Font.system(.title2, design: .monospaced, weight: .bold)
        public static let metricInline = Font.system(.callout, design: .monospaced, weight: .semibold)
        public static let metricUnit = Font.system(.footnote, design: .monospaced, weight: .medium)
        public static let metricMicro = Font.system(.caption2, design: .monospaced, weight: .medium)
        public static let panelLegend = Font.system(.caption2, design: .monospaced, weight: .semibold)
        public static let panelLegendTracking: CGFloat = 1.6

        // Scalable text tokens — text-style-based so they react to Dynamic Type.
        public static let display = Font.system(.largeTitle, weight: .bold)
        public static let title = Font.system(.title3, weight: .semibold)
        public static let headline = Font.system(.headline)
        public static let body = Font.system(.body)
        public static let sectionHeading = Font.system(.subheadline, weight: .semibold)
        public static let sectionLabel = Font.system(.footnote, weight: .medium)
        public static let caption = Font.system(.caption, weight: .medium)
        public static let micro = Font.system(.caption2, weight: .medium)
    }

    public extension View {
        func sectionLabelStyle(_ opacity: Double = Opacity.soft) -> some View {
            self
                .font(Typography.sectionLabel)
                .foregroundStyle(Ink.primary.opacity(opacity))
                .textCase(nil)
                .tracking(0)
        }

        func sectionHeadingStyle(_ opacity: Double = Opacity.strong) -> some View {
            self
                .font(Typography.sectionHeading)
                .foregroundStyle(Ink.primary.opacity(opacity))
                .textCase(nil)
                .tracking(0)
        }
    }

#endif
