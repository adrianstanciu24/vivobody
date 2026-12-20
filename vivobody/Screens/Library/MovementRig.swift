//
//  MovementRig.swift
//  vivobody
//
//  Binds the playback meshes to shared joints and keeps each grip attached to its palm.
//

import SceneKit

struct MovementRig {
    private let bones: [SCNNode]
    private let joints: MovementJoints

    init?(scene: SCNScene, channels: [String: MuscleMapChannels], movement: Demonstration, activeSide: [String: Float]) {
        guard let url = Bundle.main.url(forResource: "MovementRig", withExtension: "bin"),
              let data = try? Data(contentsOf: url, options: .mappedIfSafe),
              let archive = try? PropertyListDecoder().decode(PlaybackArchive.self, from: data),
              archive.joints.count == 72 else { return nil }
        func joint(_ offset: Int) -> Point3 {
            archive.joints.withUnsafeBytes { bytes in
                Point3(bytes.loadUnaligned(fromByteOffset: offset, as: Float.self),
                       bytes.loadUnaligned(fromByteOffset: offset + 4, as: Float.self),
                       bytes.loadUnaligned(fromByteOffset: offset + 8, as: Float.self))
            }
        }
        joints = MovementJoints(hip: joint(0), knee: joint(12), ankle: joint(24),
                                shoulder: joint(36), elbow: joint(48), wrist: joint(60))

        let articulated = movement.spineHeight != nil || movement.shoulderGlide
        bones = (0 ..< (articulated ? 18 : 17)).map { _ in SCNNode() }
        let pivot = SCNNode()
        pivot.name = "bodyPivot"
        scene.rootNode.addChildNode(pivot)
        bones.forEach(pivot.addChildNode)
        let transforms = bones.map { _ in NSValue(scnMatrix4: SCNMatrix4Identity) }
        let filaments = UIImage(named: "MovementFilaments")
        for (name, mesh) in archive.batches(channels: channels, activeSide: activeSide) {
            let geometry = mesh.geometry()
            let node = SCNNode(geometry: geometry)
            node.name = name
            ThermalSculpture.install(on: node, flow: mesh.flow, filaments: filaments)
            guard let mapped = node.geometry else { continue }
            let count = mesh.binding.count / 2
            var indices = [SIMD2<UInt8>]()
            var weights = [SIMD2<Float>]()
            indices.reserveCapacity(count)
            weights.reserveCapacity(count)
            mesh.binding.withUnsafeBytes { bytes in
                for i in stride(from: 0, to: bytes.count, by: 2) {
                    let pair = bytes[i]
                    let fraction = Float(bytes[i + 1]) / 255
                    indices.append(SIMD2(pair & 15, pair >> 4))
                    weights.append(SIMD2(1 - fraction, fraction))
                }
            }
            // Bone 17 either bends the spine or translates the outer clavicle and deltoid.
            // The archive only allows two influences, so preserve existing limb weights.
            if articulated {
                let split = movement.spineHeight.map { joints.hip.y + $0 }
                let unilateral = movement.unilateralArm
                mesh.vertices.withUnsafeBytes { bytes in
                    for i in indices.indices where indices[i].x == 0 || indices[i].y == 0 {
                        let y = bytes.loadUnaligned(fromByteOffset: i * 24 + 4, as: Float.self)
                        let blend: Float
                        if let split {
                            blend = simd_clamp((y - split) / 0.16 + 0.5, 0, 1)
                        } else {
                            let lateral = bytes.loadUnaligned(fromByteOffset: i * 24, as: Float.self)
                            let x = unilateral ? lateral : abs(lateral)
                            blend = simd_clamp((x - 0.035) / 0.115, 0, 1)
                                * simd_clamp((y - 1.23) / 0.16, 0, 1) * simd_clamp((1.59 - y) / 0.08, 0, 1)
                        }
                        if indices[i].x == 0, weights[i].y == 0 {
                            indices[i].y = 17
                            weights[i] = [1 - blend, blend]
                        } else if blend > 0.5 {
                            if indices[i].x == 0 {
                                indices[i].x = 17
                            }
                            if indices[i].y == 0 {
                                indices[i].y = 17
                            }
                        }
                    }
                }
            }
            // The archive shares a bone between palm and forearm. Split it at
            // the wrist only for poses constrained by a floor or shared bar.
            if movement.handDirection(forearm: .zero) != nil {
                let wrist = joints.wrist
                mesh.vertices.withUnsafeBytes { bytes in
                    for i in indices.indices where indices[i].x == 5 || indices[i].x == 10 {
                        let x = bytes.loadUnaligned(fromByteOffset: i * 24, as: Float.self)
                        let y = bytes.loadUnaligned(fromByteOffset: i * 24 + 4, as: Float.self)
                        let reach = (abs(x) - wrist.x) * 0.56 + (wrist.y - y) * 0.83
                        if reach > -0.018 {
                            let blend = simd_clamp((reach + 0.018) / 0.036, 0, 1)
                            indices[i].y = x > 0 ? 15 : 16
                            weights[i] = [1 - blend, blend]
                        }
                    }
                }
            }
            let influence = SCNGeometrySource(data: weights.withUnsafeBytes { Data($0) }, semantic: .boneWeights,
                                              vectorCount: count, usesFloatComponents: true, componentsPerVector: 2,
                                              bytesPerComponent: 4, dataOffset: 0, dataStride: 8)
            let ids = SCNGeometrySource(data: indices.withUnsafeBytes { Data($0) }, semantic: .boneIndices,
                                        vectorCount: count, usesFloatComponents: false, componentsPerVector: 2,
                                        bytesPerComponent: 1, dataOffset: 0, dataStride: 2)
            node.skinner = SCNSkinner(baseGeometry: mapped, bones: bones, boneInverseBindTransforms: transforms,
                                      boneWeights: influence, boneIndices: ids)
            pivot.addChildNode(node)
        }
    }
}

private extension SCNNode {
    /// Blender exported world-space rest vertices, so each bone maps its
    /// rest pivot directly to the posed joint rather than inheriting a parent.
    func pose(_ rest: Point3, at target: Point3, rotation: simd_quatf) {
        simdOrientation = rotation
        simdPosition = target - rotation.act(rest)
    }
}

extension MovementRig {
    func pose(_ movement: Demonstration, progress: Float, equipment: MovementEquipment?) {
        let recipe = movement.recipe
        let stance = joints.legs(movement, progress)
        let working = joints.arm(movement, progress, legs: stance)
        bones[0].pose(joints.hip, at: stance.hip, rotation: stance.trunk)
        if let chest = stance.chestRotation {
            bones[17].pose(joints.hip + stance.spinePivot, at: stance.torsoPoint(stance.spinePivot), rotation: chest)
        } else if movement.shoulderGlide {
            bones[17].pose(joints.shoulder, at: working.shoulder, rotation: stance.trunk)
        }
        for (index, sign) in [Float(1), -1].enumerated() {
            let resting = index == 1 && movement.singleArmRow
            let arm = if index == 1, let recipe {
                recipe.arm(joints, progress, legs: stance, other: true)
            } else if resting {
                joints.restingArm(stance)
            } else if index == 1, movement == .cableReverse {
                joints.flyArm(movement, progress, origin: working.shoulder, side: sign)
            } else {
                working
            }
            let legs = index == 0 ? stance : recipe?.legs(joints, progress, other: true) ?? joints.otherLeg(movement, progress, stance: stance)
            let mirror = Point3(sign, 1, 1)
            let base = 1 + index * 5
            func align(_ from: Point3, _ to: Point3) -> simd_quatf {
                simd_quatf(from: simd_normalize(from * mirror), to: simd_normalize(to * mirror))
            }
            var thigh = align(joints.knee - joints.hip, legs.knee - legs.hip)
            if legs.thighTwist != 0 {
                let axis = simd_normalize((legs.knee - legs.hip) * mirror)
                thigh = simd_quatf(angle: sign * legs.thighTwist, axis: axis) * thigh
            }
            let shin = align(joints.ankle - joints.knee, legs.ankle - legs.knee)
            bones[base].pose(joints.hip * mirror, at: legs.hip * mirror, rotation: thigh)
            bones[base + 1].pose(joints.ankle * mirror, at: legs.ankle * mirror, rotation: shin)
            let yaw = simd_quatf(angle: sign * (movement == .sumo ? 0.57 : legs.footYaw), axis: [0, 1, 0])
            let roll = simd_quatf(angle: sign * legs.footRoll, axis: [0, 0, 1])
            let foot = roll * yaw * simd_quatf(angle: legs.footPitch, axis: [1, 0, 0])
            bones[base + 2].pose(joints.ankle * mirror, at: legs.ankle * mirror, rotation: foot)
            let upper = align(joints.elbow - joints.shoulder, arm.elbow - arm.shoulder)
            bones[base + 3].pose(joints.shoulder * mirror, at: arm.shoulder * mirror, rotation: upper)
            let lower = simd_normalize((arm.wrist - arm.elbow) * mirror)
            let palm = arm.palm * mirror
            let wrist = arm.wrist * mirror
            let rest = simd_normalize((joints.wrist - joints.elbow) * mirror)
            let axis = simd_normalize(Point3(rest.x, rest.y, 0))
            let inward = Point3(sign * axis.y, -sign * axis.x, 0)
            let swing = simd_quatf(from: rest, to: lower)
            let rotation: simd_quatf
            if let direction = movement.handDirection(forearm: lower) {
                func basis(_ along: Point3, _ normal: Point3) -> simd_float3x3 {
                    let cross = simd_cross(along, normal)
                    let fallback = Point3(0, 0, 1)
                    let across = simd_normalize(simd_length_squared(cross) > 0.000001 ? cross :
                        simd_cross(along, abs(along.z) < 0.9 ? fallback : [1, 0, 0]))
                    return simd_float3x3(along, simd_cross(across, along), across)
                }
                let normal = movement.plantedHands || movement == .lowPlank || movement == .trxPlank ? Point3(0, 0, -1) : palm
                let forearm = simd_quatf(basis(lower, normal) * basis(rest, inward).transpose)
                bones[base + 4].pose(joints.wrist * mirror, at: wrist, rotation: forearm)
                let fingers = if let direction = arm.fingers {
                    direction * mirror
                } else if let recipe {
                    recipe.fingers(lower * mirror, other: index == 1) * mirror
                } else {
                    resting ? lower : movement == .ballSitUp || movement.trunkGrip ? stance.chest.act([0, 0, 1]) : direction
                }
                let hand = simd_quatf(basis(fingers, palm) * basis(axis, inward).transpose)
                if movement == .wristCurl || movement == .reverseWrist {
                    rotation = simd_quatf(angle: 0.53 - 1.28 * progress, axis: [1, 0, 0]) * hand
                } else {
                    rotation = hand
                }
                bones[15 + index].pose(joints.wrist * mirror, at: wrist, rotation: rotation)
            } else {
                rotation = simd_quatf(from: swing.act(inward), to: palm) * swing
                bones[base + 4].pose(joints.wrist * mirror, at: wrist, rotation: rotation)
            }

            // The archived fingers run in the XY plane, slightly off the forearm axis.
            let finger = 11 + index * 2
            let knuckle = joints.wrist * mirror + axis * 0.098
            let joint = wrist + rotation.act(axis * 0.098)
            let open = recipe?.openHand(other: index == 1) == true || movement.plantedHands || movement == .sitUp || movement == .curlUp
                || resting || movement == .trxPlank || movement == .trxHamstring
                || movement == .reverseCrunch || movement == .bridge || movement == .singleBridge
                || movement == .singleThrust || movement == .bandThrust || movement == .straightLeg
                || movement == .stepUp || movement == .lowPlank || movement == .wallSit || movement == .hollow
                || movement == .tibialis || movement == .standingCalf || movement == .singleStandingCalf
            let flexion: Float = movement == .ballSitUp || movement == .russianTwist ? 0.40 : 1.48
            let fold = simd_quatf(angle: open ? 0 : -sign * flexion, axis: [0, 0, 1])
            let proximal = rotation * fold
            bones[finger].pose(knuckle, at: joint, rotation: proximal)
            bones[finger + 1].pose(knuckle + axis * 0.045, at: joint + proximal.act(axis * 0.045), rotation: proximal * fold)
            // Foot cradles are positioned by the ankle path, not the hand bones.
            guard let equipment else { continue }
            if movement.footStraps {
                if movement == .trxClimber {
                    let toe = foot.act([0, -0.058, 0.20])
                    equipment.grips[index].simdPosition = legs.ankle * mirror + toe
                }
                continue
            }
            let grip = equipment.grips[index]
            if movement == .ankleWalk || movement == .kneeWalk {
                let point = movement == .ankleWalk ? legs.ankle + (legs.knee - legs.ankle) * 0.16 :
                    legs.knee + (legs.hip - legs.knee) * 0.17
                grip.simdPosition = point * mirror
                continue
            }
            grip.simdPosition = wrist + rotation.act(axis * 0.078 + inward * 0.030)
            // The dip fixtures attach at the grip center but stay upright in world space.
            if movement == .dip || movement == .ringDip || movement == .assistedDip {
                continue
            }
            if movement == .machineOverhead {
                grip.eulerAngles.x = -.pi / 2
                continue
            }
            let shaft = rotation.act(Point3(0, 0, sign))
            grip.simdOrientation = simd_quatf(from: [0, 1, 0], to: shaft.y < 0 ? -shaft : shaft)
        }
        equipment?.update(stance: stance, arm: working, progress: progress)
    }
}
