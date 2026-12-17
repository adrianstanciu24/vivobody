import SwiftUI
import VivoKit

struct ExerciseAnatomyRoleRow: View {
    let role: MuscleRole
    let muscles: [Muscle]
    @Binding var selected: Muscle?

    var body: some View {
        let rgb = MuscleColor.rgb(for: role.anatomyMapChannels)
        VStack(alignment: .leading, spacing: 0) {
            Text(role.displayName.uppercased())
                .font(Typography.metricMicro)
                .foregroundStyle(Ink.secondary)
            ForEach(muscles, id: \.self) { muscle in
                Button {
                    Haptics.selection()
                    selected = selected == muscle ? nil : muscle
                } label: {
                    HStack {
                        Circle()
                            .fill(Color(red: rgb.red, green: rgb.green, blue: rgb.blue))
                            .frame(width: 9, height: 9)
                        Text(muscle.displayName).font(Typography.sectionHeading)
                        Spacer()
                        if selected == muscle {
                            Image(systemName: "scope")
                        }
                    }
                    .foregroundStyle(selected == muscle ? Tint.primaryText : Ink.primary)
                    .frame(minHeight: Space.tapMin)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(!muscle.isVisualized)
                .accessibilityAddTraits(selected == muscle ? .isSelected : [])
            }
        }
    }
}
