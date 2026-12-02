"""Render isolated studio views of Godot-exported triangles and port-snapped mockups."""

import json
import math
import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from make_parts import godot_to_blender
from part_materials import configure_material, load_catalog

ROOT = Path(__file__).resolve().parents[2]
SCRATCH = Path(sys.argv[sys.argv.index("--") + 1])
CAT = json.loads(
    (ROOT / "assets/construction_kit/catalog.json").read_text(encoding="utf8")
)
DATA = json.loads((SCRATCH / "ports.json").read_text(encoding="utf8"))
NEW = [p["id"] for p in CAT["parts"] if p["geometry"]["type"] == "lineup"]
OLD = [p["id"] for p in CAT["parts"] if p.get("visual_source")] + ["stage_wall"]
CONVERT = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))
MATERIALS, MESHES = {}, {}


def mesh(id):
    if id in MESHES:
        return MESHES[id]
    verts, faces, indices, names = [], [], [], []
    current = 0
    for line in (SCRATCH / (id + ".obj")).read_text().splitlines():
        row = line.split()
        if not row:
            continue
        if row[0] == "v":
            verts.append(godot_to_blender(tuple(map(float, row[1:4]))))
        if row[0] == "usemtl":
            name = row[1]
            if name not in names:
                names.append(name)
            current = names.index(name)
        if row[0] == "f":
            faces.append([int(v.split("/")[0]) - 1 for v in row[1:]])
            indices.append(current)
    m = bpy.data.meshes.new(id)
    m.from_pydata(verts, [], faces)
    for name in names:
        if name not in MATERIALS:
            if name in load_catalog()["materials"]:
                MATERIALS[name] = configure_material(name)
            else:
                r, g, b, metal, rough = json.loads(
                    (SCRATCH / "finishes.json").read_text()
                )[name]
                mat = bpy.data.materials.new(name)
                mat.diffuse_color = (r, g, b, 1)
                mat.metallic, mat.roughness = metal, rough
                MATERIALS[name] = mat
        m.materials.append(MATERIALS[name])
    m.polygons.foreach_set("material_index", indices)
    m.update()
    MESHES[id] = m
    return m


def instance(id, pose=Matrix.Identity(4)):
    obj = bpy.data.objects.new(id, mesh(id))
    bpy.context.collection.objects.link(obj)
    obj.matrix_world = CONVERT @ pose @ CONVERT.inverted()
    return obj


def setup():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 12
    scene.view_settings.look = "AgX - Medium High Contrast"
    scene.cycles.use_denoising = True
    scene.render.threads_mode = "FIXED"
    scene.render.threads = 8
    scene.render.film_transparent = True
    scene.world.use_nodes = True
    bg = scene.world.node_tree.nodes.get("Background")
    bg.inputs[0].default_value = (0.85, 0.91, 1, 1)
    bg.inputs[1].default_value = 0.38
    for loc, power, size, color in [
        ((-2, -3, 4), 350, 4, (1, 0.91, 0.82)),
        ((3, 1, 3), 480, 3, (0.8, 0.9, 1)),
        ((0, 3, 1), 125, 2, (1, 1, 1)),
    ]:
        data = bpy.data.lights.new("Softbox", "AREA")
        data.energy, data.shape, data.size, data.color = power, "DISK", size, color
        lamp = bpy.data.objects.new("Softbox", data)
        bpy.context.collection.objects.link(lamp)
        lamp.location = loc
        lamp.rotation_euler = (-Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    cam = bpy.data.objects.new("Product camera", bpy.data.cameras.new("Orthographic"))
    bpy.context.collection.objects.link(cam)
    scene.camera = cam
    cam.data.type = "ORTHO"
    cam.data.clip_start = 0.001
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.resolution_percentage = 100
    return scene


def photograph(scene, objects, name, direction, resolution):
    bpy.context.view_layer.update()
    points = [
        obj.matrix_world @ vertex.co for obj in objects for vertex in obj.data.vertices
    ]
    direction = Vector(godot_to_blender(direction)).normalized()
    q = (-direction).to_track_quat("-Z", "Y")
    right, up = q @ Vector((1, 0, 0)), q @ Vector((0, 1, 0))

    def bounds(v):
        values = [p.dot(v) for p in points]
        return (min(values) + max(values)) / 2, max(values) - min(values)

    x, w = bounds(right)
    y, h = bounds(up)
    z, _ = bounds(direction)
    scene.camera.rotation_euler = q.to_euler()
    scene.camera.location = right * x + up * y + direction * (z + 1.2)
    width, height = resolution
    scene.camera.data.ortho_scale = max(w, h * width / height) * 1.12
    scene.render.resolution_x, scene.render.resolution_y = resolution
    scene.render.filepath = str(SCRATCH / (name + ".png"))
    bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    scene = setup()
    if "featured" in sys.argv:
        featured = json.loads((SCRATCH / "featured.json").read_text(encoding="utf8"))
        views = {
            "arm": (0.85, 0.65, 1.25),
            "rover": (1.25, 0.72, -0.85),
            "pup": (0.92, 0.62, 1.3),
            "claw-crane": (0.9, 0.68, 1.1),
            "dash": (1.25, 0.68, -0.92),
        }
        for name, records in featured.items():
            objects = [instance(part["id"], Matrix(part["transform"])) for part in records]
            photograph(scene, objects, name, views[name], (384, 216))
            for obj in objects:
                bpy.data.objects.remove(obj, do_unlink=True)
    elif "robots" in sys.argv:
        from lineup_poses import assemblies

        for name, records, direction in assemblies(DATA, SCRATCH):
            objects = [instance(id, pose) for id, pose in records]
            photograph(scene, objects, name, direction, (1000, 790))
            for obj in objects:
                bpy.data.objects.remove(obj, do_unlink=True)
    else:
        for id in NEW + OLD:
            d = (
                (0.85, 0.72, -1.25)
                if id.startswith("shell_") or id == "kit_sensor_mast"
                else (0.82, 0.68, 1.25)
            )
            for prefix in ["", "base-"] if id in OLD else [""]:
                obj = instance(prefix + id)
                photograph(scene, [obj], prefix + id + "-front", d, (520, 408))
                if not prefix:
                    photograph(
                        scene, [obj], id + "-rear", (-d[0], 0.46, -d[2]), (520, 408)
                    )
                bpy.data.objects.remove(obj, do_unlink=True)
