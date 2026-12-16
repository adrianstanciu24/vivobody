//
//  ExerciseComparisonPalette.swift
//  vivobody
//
//  Contrast-safe UI colors for Exercise Comparison identity labels and
//  selected controls. These are deliberately separate from MuscleColor's
//  mesh-oriented anatomy ramps: a color that reads well across a shaded 3D
//  surface is not automatically accessible as small text on a flat card.
//

nonisolated enum ExerciseComparisonPalette {
    /// A/B label color on the screen background and content cards.
    static func labelRGB(for tint: MuscleMapTint) -> MuscleColor.RGB {
        switch tint {
        case .accent:
            MuscleColor.RGB(red: 1.00, green: 0.48, blue: 0.10)
        case .compare:
            MuscleColor.RGB(red: 0.38, green: 0.62, blue: 1.00)
        }
    }

    /// Selected controls use the same bright variants with
    /// black foreground content. Each pairing exceeds 7:1 before the system
    /// glass treatment, leaving margin for material blending.
    static func controlFillRGB(for tint: MuscleMapTint) -> MuscleColor.RGB {
        switch tint {
        case .accent:
            MuscleColor.RGB(red: 1.00, green: 0.48, blue: 0.10)
        case .compare:
            MuscleColor.RGB(red: 0.38, green: 0.62, blue: 1.00)
        }
    }

    static let controlForegroundRGB = MuscleColor.RGB(red: 0, green: 0, blue: 0)
}
