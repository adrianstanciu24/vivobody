import SwiftUI
import VivoKit

struct LibraryThumbnail: View {
    let item: ExerciseCatalogItem

    var body: some View {
        Group {
            if let pose {
                Image(pose)
                    .resizable()
                    .scaledToFit()
            } else {
                Image(systemName: symbol)
                    .font(.system(size: 30, weight: .light))
                    .foregroundStyle(Ink.secondary)
            }
        }
        .frame(width: 68, height: 68)
        .background {
            RadialGradient(
                colors: [Ink.studio.opacity(0.14), .clear],
                center: .center, startRadius: 4, endRadius: 50
            )
            .mask { CalendarDayStamp(trained: true, isToday: false, ink: .white) }
            .padding(-Space.sm)
        }
        .accessibilityHidden(true)
    }

    private var pose: ImageResource? {
        guard let family = item.familyID, let id = item.catalogID else { return nil }
        switch family {
        case "chest-fly":
            switch item.equipment {
            case .band: return .moveBandFly
            case .machine: return .movePecDeck
            default: return .moveFly
            }
        case "horizontal-press", "incline-press", "decline-press":
            if id.contains("push-up") {
                return .movePushUp
            }
            return id.contains("bench-press") || id.contains("floor-press") ? .moveBench : nil
        case "dip", "seated-dip-press": return .moveDip
        case "vertical-press", "push-press": return item.equipment == .bodyweight ? nil : .moveOverhead
        case "shoulder-abduction-raise": return .moveRaise
        case "elbow-flexion": return .moveCurl
        case "elbow-extension": return id.contains("overhead") ? .moveExtension : nil
        case "vertical-pull": return id.contains("pulldown") ? .movePulldown : .movePullUp
        case "shoulder-extension-row", "shoulder-horizontal-abduction-row": return .moveRow
        case "conventional-deadlift", "romanian-deadlift", "trap-bar-deadlift", "sumo-deadlift", "single-leg-deadlift":
            return .moveDeadlift
        case "farmer-carry", "suitcase-carry": return .moveCarry
        case "bilateral-squat", "landmine-squat", "suspension-assisted-single-leg-squat": return .moveSquat
        case "dynamic-lunge", "walking-lunge", "split-stance-squat", "landmine-reverse-lunge-knee-drive": return .moveLunge
        case "bodyweight-glute-bridge", "hip-thrust-bridge", "belt-loaded-machine-glute-bridge",
             "banded-single-leg-hip-thrust", "bodyweight-single-leg-hip-thrust": return .moveBridge
        case "ankle-plantarflexion": return .moveCalf
        case "knee-extension": return .moveKneeExtension
        case "anti-extension", "forearm-plank-arm-reach", "forearm-plank-hip-drop", "high-plank-hold": return .movePlank
        case "spine-flexion", "bicycle-crunch", "straight-leg-hip-flexion-sit-up": return .moveCrunch
        case "hanging-leg-raise": return .moveLegRaise
        case "russian-twist": return .moveTwist
        case "spine-rotation", "standing-band-trunk-rotation": return .moveChop
        default: return nil
        }
    }

    private var symbol: String {
        switch item.pattern {
        case .core: "figure.core.training"
        case .lunge, .squat: "figure.strengthtraining.functional"
        case .carry: "figure.walk"
        case .push, .pull, .hinge, .hang: "figure.strengthtraining.traditional"
        case nil: "dumbbell"
        }
    }
}
