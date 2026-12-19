//
//  MovementRig.swift
//  vivobody
//
//  Binds the playback meshes to shared joints and keeps each grip attached to its palm.
//

import SceneKit

struct MovementRig {
    private let bones = (0 ..< 15).map { _ in SCNNode() }
    private let joints: MovementJoints

    init?(scene: SCNScene, channels: [String: MuscleMapChannels]) {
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

        let pivot = SCNNode()
        pivot.name = "bodyPivot"
        scene.rootNode.addChildNode(pivot)
        bones.forEach(pivot.addChildNode)
        let transforms = bones.map { _ in NSValue(scnMatrix4: SCNMatrix4Identity) }
        let filaments = UIImage(named: "MovementFilaments")
        for (name, mesh) in archive.batches(channels: channels) {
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
    func pose(_ movement: Demonstration, progress: Float, grips: [SCNNode]) {
        let legs = joints.legs(movement, progress)
        let arm = joints.arm(movement, progress, legs: legs)
        bones[0].pose(joints.hip, at: legs.hip, rotation: legs.trunk)
        for (index, sign) in [Float(1), -1].enumerated() {
            let mirror = Point3(sign, 1, 1)
            let base = 1 + index * 5
            func align(_ from: Point3, _ to: Point3) -> simd_quatf {
                simd_quatf(from: simd_normalize(from * mirror), to: simd_normalize(to * mirror))
            }
            let thigh = align(joints.knee - joints.hip, legs.knee - legs.hip)
            let shin = align(joints.ankle - joints.knee, legs.ankle - legs.knee)
            bones[base].pose(joints.hip * mirror, at: legs.hip * mirror, rotation: thigh)
            bones[base + 1].pose(joints.ankle * mirror, at: legs.ankle * mirror, rotation: shin)
            bones[base + 2].simdPosition = (legs.ankle - joints.ankle) * mirror
            let upper = align(joints.elbow - joints.shoulder, arm.elbow - arm.shoulder)
            bones[base + 3].pose(joints.shoulder * mirror, at: arm.shoulder * mirror, rotation: upper)
            let lower = simd_normalize((arm.wrist - arm.elbow) * mirror)
            let palm = arm.palm * mirror
            let wrist = arm.wrist * mirror
            let rest = simd_normalize((joints.wrist - joints.elbow) * mirror)
            let axis = simd_normalize(Point3(rest.x, rest.y, 0))
            let inward = Point3(sign * axis.y, -sign * axis.x, 0)
            let swing = simd_quatf(from: rest, to: lower)
            let twist = simd_quatf(from: swing.act(inward), to: palm)
            let rotation = twist * swing
            bones[base + 4].pose(joints.wrist * mirror, at: wrist, rotation: rotation)

            // The archived fingers run in the XY plane, slightly off the forearm axis.
            let finger = 11 + index * 2
            let knuckle = joints.wrist * mirror + axis * 0.098
            let joint = wrist + rotation.act(axis * 0.098)
            let fold = simd_quatf(angle: -sign * 1.48, axis: [0, 0, 1])
            let proximal = rotation * fold
            bones[finger].pose(knuckle, at: joint, rotation: proximal)
            bones[finger + 1].pose(knuckle + axis * 0.045, at: joint + proximal.act(axis * 0.045), rotation: proximal * fold)
            let grip = grips[index]
            grip.simdPosition = wrist + rotation.act(axis * 0.078 + inward * 0.030)
            let shaft = rotation.act(Point3(0, 0, sign))
            grip.simdOrientation = simd_quatf(from: [0, 1, 0], to: shaft.y < 0 ? -shaft : shaft)
        }
    }
}
