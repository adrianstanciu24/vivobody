//
//  ThermalFocus.swift
//  vivobody
//
//  Camera marks in the baked model's Y-up space. Only the strongest
//  authored roles direct the camera; assists stay visible without
//  pulling a compound exercise into a full-body shot.
//

import Foundation

nonisolated struct ThermalFocus: Equatable {
    struct Pick: Equatable {
        let muscle: Muscle
        /// VoiceOver can inspect muscles without a visible mesh or a tap.
        let point: SIMD3<Float>?

        static let inspectionY: CGFloat = 0.40
    }

    struct Pose: Equatable {
        let angle: Float
        let y: Float
        let field: CGFloat
        var x: Float = 0

        static let full = Pose(angle: -0.24, y: 0.80, field: 34.8)
        static let portrait = Pose(angle: -0.43, y: 1.44, field: 11.7)

        static func framing(_ involvement: Muscle.Involvement) -> Self {
            let targets = !involvement.primary.isEmpty ? involvement.primary : involvement.secondary
            let groups = Set(targets.map(\.group))
            let rear: Set<Muscle> = [
                .deltoidPosterior, .externalRotators, .triceps, .bicepsFemoris, .medialHamstrings,
                .gluteMax, .gluteMed, .gluteMin, .gastrocnemius, .soleus
            ]
            let behind = targets.count { $0.group == .back || rear.contains($0) }
            let back = behind * 2 > targets.count
            if groups.contains(.legs) {
                if !groups.isDisjoint(with: [.chest, .back, .shoulders, .arms]) {
                    return Pose(angle: back ? 2.86 : full.angle, y: full.y, field: full.field)
                }
                let lowerLeg: Set<Muscle> = [
                    .gastrocnemius, .soleus, .tibialisAnterior, .fibularisLongusBrevis, .fibularisTertius,
                    .toeExtensors, .flexorHallucisLongus
                ]
                let calves = targets.contains(where: lowerLeg.contains)
                let isolated = targets.allSatisfy(lowerLeg.contains)
                return Pose(angle: back ? 2.65 : -0.34,
                            y: isolated ? 0.30 : calves ? 0.54 : 0.65,
                            field: isolated ? 12 : calves ? 20.6 : 15.5)
            }
            if !groups.isEmpty && groups.isSubset(of: [.core, .arms]) {
                return Pose(angle: back ? 2.25 : -0.78, y: 1.21, field: 19.2)
            }
            if groups.contains(.back) && !groups.contains(.chest) || back {
                return Pose(angle: 2.72, y: 1.37, field: 14.5)
            }
            return .portrait
        }
    }

    var pose: Pose
    let exerciseID: UUID?
    let history: Bool
    let pick: Pick?
    var timeline = false

    var framing: Pose {
        history && !timeline ? .full : pose
    }

    var wide: Bool {
        framing.field >= 30 && pick == nil
    }

    var cropped: Bool {
        framing.y < 1 && !wide || pick != nil
    }
}
