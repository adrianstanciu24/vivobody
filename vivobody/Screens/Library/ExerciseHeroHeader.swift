import SwiftUI
import VivoKit

struct ExerciseHeroHeader: View {
    let name: String
    let modality: ExerciseModality
    let equipment: Equipment

    var body: some View {
        VStack(alignment: .leading, spacing: Space.sm) {
            if !name.localizedCaseInsensitiveContains(equipment.displayName) {
                Text(equipment.displayName.uppercased())
                    .font(Typography.metricUnit)
                    .foregroundStyle(Tint.primaryText)
                    .tracking(1.4)
            }
            Text(name)
                .font(.system(.largeTitle, design: .rounded, weight: .bold))
                .tracking(-1)
                .foregroundStyle(Ink.primary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityRepresentation {
            VStack {
                Text(name).accessibilityAddTraits(.isHeader)
                Text(modality.displayName.uppercased()).accessibilityValue(equipment.displayName)
            }
        }
    }
}
