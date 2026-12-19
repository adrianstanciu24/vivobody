"""Run with Blender -b VivoBody-Master.blend --disable-autoexec -P <this file>."""
import plistlib
import struct
from collections import defaultdict
from pathlib import Path

import bpy
from mathutils import Vector
from mathutils.kdtree import KDTree

resources = Path(__file__).resolve().parents[1] / "vivobody" / "Resources"
master = bpy.data.objects["VivoBody | Anatomy"]
wrist = master.matrix_world @ master.data.bones["Wrist_Rotate_L"].head_local


def channel(name, p):
    offset = 0 if p.x > 0 else 5
    if name.startswith("Femur"):
        return offset + 1
    if name.startswith(("Tibia", "Knee", "Patella")):
        return offset + 2
    if name.startswith(("Arch", "Ankle", "Toes")) or (name.startswith("bone") and p.z < .25):
        return offset + 3
    if name.startswith("Shoulder"):
        return offset + 4
    if name.startswith(("Elbow", "Forearm", "Wrist", "Finger", "bone")):
        return offset + 5
    return 0


def bindings(objects):
    tree = KDTree(sum(len(o.data.vertices) for o in objects))
    weights = []
    for obj in objects:
        matrix = obj.matrix_world
        groups = [g.name for g in obj.vertex_groups]
        for v in obj.data.vertices:
            p = matrix @ v.co
            tree.insert(p, len(weights))
            influence = defaultdict(float)
            for g in v.groups:
                influence[channel(groups[g.group], p)] += g.weight
            weights.append(influence)
    tree.balance()
    return tree, weights


def match(tree, weights, point):
    # Two extra segments per hand fold the archived open fingers around a grip.
    if abs(point.x) > .41:
        reach = (abs(point.x) - wrist.x) * .56 + (wrist.z - point.z) * .83
        if reach > .098:
            finger = 11 if point.x > 0 else 13
            return finger + int(reach > .143), 0
    # The app archive splits UV seams and includes subdivided meshes.
    # Interpolate within each muscle, never across neighboring muscles.
    nearest = tree.find_n(point, 3)
    mixed = defaultdict(float)
    for _, i, distance in nearest:
        for bone, w in weights[i].items():
            mixed[bone] += w / max(distance, .00001)**2
        if distance < .00001:
            break
    major, minor = (sorted(mixed, key=mixed.get, reverse=True) + [0, 0])[:2]
    total = mixed[major] + mixed[minor]
    share = round(255 * mixed[minor] / total) if total and major != minor else 0
    if not share:
        minor = 0
    return major | (minor << 4), share


def resolve(uid):
    return archive[uid.data]


def buffer(uid):
    value = resolve(uid)
    return value["NS.bytes"] if isinstance(value, dict) else value


def simplify(name, geometry, source, flow):
    # Weld the archive's split UV seams before collapse. The thermal UVs are
    # continuous at these seams and travel with the surviving vertices.
    positions = list(struct.iter_unpack("<3f", buffer(source["data"])))
    unique = dict.fromkeys(positions)
    remap = {p: i for i, p in enumerate(unique)}
    indices = [remap[p] for p in positions]
    triangles = []
    for uid in resolve(geometry["elements"])["NS.objects"]:
        element = resolve(uid)
        assert element["primitiveType"] == 0
        fmt = "<3H" if element["bytesPerIndex"] == 2 else "<3I"
        triangles.extend((indices[a], indices[b], indices[c])
                         for a, b, c in struct.iter_unpack(fmt, buffer(element["elementData"])))
    mesh = bpy.data.meshes.new("Playback")
    mesh.from_pydata(list(unique), [], triangles)
    mesh.validate()
    if flow:
        field = mesh.attributes.new("thermal", "FLOAT_VECTOR", "POINT")
        for index, values in zip(indices, struct.iter_unpack("<6f", flow), strict=True):
            u, v, fade, green, blue, alpha = values
            assert fade == green == blue and alpha == 1
            field.data[index].vector = (u, v, fade)

    obj = bpy.data.objects.new("Playback", mesh)
    bpy.context.scene.collection.objects.link(obj)
    modifier = obj.modifiers.new("Playback budget", "DECIMATE")
    modifier.ratio = .47 if flow else .24
    modifier.use_collapse_triangulate = True
    evaluated = obj.evaluated_get(bpy.context.evaluated_depsgraph_get())
    reduced = evaluated.data
    reduced.calc_loop_triangles()
    assert 0 < len(reduced.vertices) < 65536 and reduced.loop_triangles
    vertices = b"".join(struct.pack("<6f", *v.co, *v.normal) for v in reduced.vertices)
    faces = b"".join(struct.pack("<3H", *tri.vertices) for tri in reduced.loop_triangles)
    objects = ([o for o in bpy.data.collections["Full body | Skeleton"].objects if o.type == "MESH"]
               if name == "Skeleton" else [bpy.data.objects[name + ".002"]])
    tree, weights = bindings(objects)
    binding = bytearray()
    for v in reduced.vertices:
        x, y, z = v.co
        binding.extend(match(tree, weights, Vector((x, -z, y))))
    packed = {"vertices": vertices, "faces": faces, "binding": bytes(binding)}
    if flow:
        packed["flow"] = b"".join(struct.pack("<6f", u, v, f, f, f, 1)
                                  for u, v, f in (item.vector for item in reduced.attributes["thermal"].data))
    bpy.data.objects.remove(obj, do_unlink=True)
    bpy.data.meshes.remove(mesh)
    return packed


with (resources / "BodyModel.scn").open("rb") as file:
    archive = plistlib.load(file)["$objects"]
with (resources / "ThermalFlow.bin").open("rb") as file:
    flows = plistlib.load(file)

meshes = {}
for node in archive:
    if not isinstance(node, dict) or "geometry" not in node:
        continue
    geometry = resolve(node["geometry"])
    sources = resolve(geometry["kGeometrySourceSemanticVertex"])["NS.objects"]
    if not sources:
        continue
    name = resolve(node["name"])
    source = resolve(sources[0])
    assert source["dataStride"] == 12 and source["dataOffset"] == 0
    meshes[name] = simplify(name, geometry, source, flows.get(name))

count = sum(len(mesh["vertices"]) // 24 for mesh in meshes.values())
print(len(meshes), "meshes,", count, "vertices")
assert 100000 <= count <= 150000

# Keep RGB: SceneKit maps grayscale PNGs to R8Unorm_sRGB, unavailable on Simulator.
texture = bpy.data.images.load(str(resources / "ThermalFilaments.png"))
texture.scale(512, 512)
settings = bpy.context.scene.render.image_settings
settings.file_format = "PNG"
settings.color_mode = "RGB"
settings.color_depth = "8"
bpy.context.scene.view_settings.view_transform = "Standard"
texture.save_render(str(resources / "MovementFilaments.png"))

joints = bytearray()
for name in ("Femur_Rot_L", "Tibia_Bone_L", "Ankle_Rot_L",
             "Shoulder_Rotate_L", "Elbow_Rot_L", "Wrist_Rotate_L"):
    x, y, z = master.matrix_world @ master.data.bones[name].head_local
    joints.extend(struct.pack("<3f", x, z, -y))
output = resources / "MovementRig.bin"
output.write_bytes(plistlib.dumps({"joints": bytes(joints), "meshes": meshes}, fmt=plistlib.FMT_BINARY))
print(output.stat().st_size, "bytes")
