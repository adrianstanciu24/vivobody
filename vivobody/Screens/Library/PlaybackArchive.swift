//
//  PlaybackArchive.swift
//  vivobody
//
//  Batches playback geometry by thermal role without loading the full-resolution anatomy archive.
//

import SceneKit

/// Playback-only buffers from export_movement_rig.py. The high-resolution
/// anatomy archive and its thermal atlas are never decoded by the player.
struct PlaybackArchive: Decodable {
    let joints: Data
    let meshes: [String: Mesh]

    struct Mesh: Decodable {
        var vertices: Data
        var faces: Data
        var binding: Data
        var flow: Data?

        var count: Int {
            vertices.count / 24
        }

        func geometry() -> SCNGeometry {
            func source(_ semantic: SCNGeometrySource.Semantic, offset: Int) -> SCNGeometrySource {
                SCNGeometrySource(data: vertices, semantic: semantic, vectorCount: count,
                                  usesFloatComponents: true, componentsPerVector: 3,
                                  bytesPerComponent: 4, dataOffset: offset, dataStride: 24)
            }
            let triangles = SCNGeometryElement(data: faces, primitiveType: .triangles,
                                               primitiveCount: faces.count / 6, bytesPerIndex: 2)
            return SCNGeometry(sources: [source(.vertex, offset: 0), source(.normal, offset: 12)],
                               elements: [triangles])
        }

        mutating func append(_ mesh: Mesh) {
            let base = UInt16(count)
            let start = faces.count
            faces.append(mesh.faces)
            faces.withUnsafeMutableBytes { buffer in
                let indices = buffer.bindMemory(to: UInt16.self)
                for i in start / 2 ..< indices.count {
                    indices[i] += base
                }
            }
            vertices.append(mesh.vertices)
            binding.append(mesh.binding)
            if let extra = mesh.flow {
                flow?.append(extra)
            }
        }
    }

    /// All bones are in the same rest space. Surfaces with the same heat
    /// and texture can share a draw call, up to the 16-bit index limit.
    func batches(channels: [String: MuscleMapChannels], activeSide: [String: Float]) -> [(String, Mesh)] {
        struct Key: Hashable {
            let intensity: Double?
            let mapped: Bool
            let side: Float?
        }
        var batches: [(String, Mesh)] = []
        var lookup: [Key: Int] = [:]
        for (name, mesh) in meshes.sorted(by: { $0.key < $1.key }) {
            let key = Key(intensity: channels[name]?.intensity, mapped: mesh.flow != nil, side: activeSide[name])
            if let index = lookup[key], batches[index].1.count + mesh.count <= Int(UInt16.max) {
                batches[index].1.append(mesh)
            } else {
                lookup[key] = batches.count
                batches.append((name, mesh))
            }
        }
        return batches
    }
}
