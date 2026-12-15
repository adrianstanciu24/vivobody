"""Rebuild Today's surface data: blender -b VivoBody-Master.blend -P Scripts/export_thermal.py"""

import plistlib
import struct
from pathlib import Path

import bpy
import numpy as np
from mathutils.kdtree import KDTree

RESOURCES = Path(__file__).resolve().parents[1] / "vivobody" / "Resources"


def archived_vertices():
    with (RESOURCES / "BodyModel.scn").open("rb") as archive:
        objects = plistlib.load(archive)["$objects"]

    def resolve(reference):
        return objects[reference.data]

    vertices = {}
    for node in objects:
        if not isinstance(node, dict) or "geometry" not in node or "name" not in node:
            continue
        geometry = resolve(node["geometry"])
        sources = resolve(geometry["kGeometrySourceSemanticVertex"])
        if not sources["NS.objects"]:
            continue
        source = resolve(sources["NS.objects"][0])
        data = resolve(source["data"])
        if isinstance(data, dict):
            data = data["NS.bytes"]
        vertices[resolve(node["name"])] = np.ndarray(
            (source["vectorCount"], 3), "<f4", data, source["dataOffset"], (source["dataStride"], 4)
        )
    return vertices


def transfer(obj, positions):
    # SceneKit splits vertices at UV seams and hard edges. Match in the neutral
    # pose, converting Blender's Z-up coordinates to the archive's Y-up space.
    mesh = obj.data
    tree = KDTree(len(mesh.vertices))
    flow = mesh.uv_layers["Silver flow"].data
    belly = mesh.attributes["Muscle belly"].data
    samples = {}
    for loop in mesh.loops:
        index = loop.vertex_index
        u, v = flow[loop.index].uv
        fade = min(1, max(0, belly[index].value))
        samples[index] = struct.pack("<6f", u, 1 - v, fade, fade, fade, 1)
    for index in samples:
        x, y, z = obj.matrix_world @ mesh.vertices[index].co
        tree.insert((x, z, -y), index)
    tree.balance()

    result = bytearray()
    worst = 0
    for point in positions:
        _, index, distance = tree.find(point)
        worst = max(worst, distance)
        result.extend(samples[index])
    if worst > 0.001:
        raise ValueError(f"{obj.name}: pose mismatch ({worst * 1000:.3f} mm)")
    return bytes(result), worst


def export():
    vertices = archived_vertices()
    muscles = [o for o in bpy.context.scene.objects if o.type == "MESH" and "Silver flow" in o.data.uv_layers]
    if not muscles:
        raise ValueError("Expected the neutral VivoBody master with Silver flow UVs")
    for obj in muscles:
        for modifier in obj.modifiers:
            if modifier.type == "SUBSURF":
                modifier.levels = 1
    graph = bpy.context.evaluated_depsgraph_get()
    fields = {}
    worst = 0
    for obj in muscles:
        name = obj.name.split(".")[0]
        fields[name], distance = transfer(obj.evaluated_get(graph), vertices[name])
        worst = max(worst, distance)

    image = bpy.data.images["Obsidian | Directional filaments"]
    scene = bpy.context.scene
    scene.view_settings.view_transform = "Raw"
    scene.view_settings.look = "None"
    scene.view_settings.exposure = 0
    scene.view_settings.gamma = 1
    scene.render.image_settings.file_format = "PNG"
    # SceneKit requests an unsupported single-channel sRGB format for grayscale PNGs.
    scene.render.image_settings.color_mode = "RGB"
    scene.render.image_settings.color_depth = "8"
    image.save_render(str(RESOURCES / "ThermalFilaments.png"), scene=scene)
    with (RESOURCES / "ThermalFlow.bin").open("wb") as output:
        plistlib.dump(fields, output, fmt=plistlib.FMT_BINARY)
    print(f"Transferred {len(fields)} meshes, largest vertex offset {worst * 1000:.3f} mm")


export()
