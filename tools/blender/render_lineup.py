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
VIEWS = {
    "arm": ((0.85, 0.62, 1.25), (0.05, 0.27, 1), (-1.10, 0.63, -0.78)),
    "rover": ((1.25, 0.65, -0.85), (0.10, 0.27, -1), (-1.15, 0.70, 0.84)),
    "pup": ((0.92, 0.49, 1.3), (1, 0.21, 0.05), (-0.9, 0.67, -1.10)),
    "claw-crane": ((0.9, 0.58, 1.1), (0.05, 0.32, 1), (-1.1, 0.6, -0.88)),
    "dash": ((1.25, 0.53, -0.92), (0.08, 0.21, -1), (-1.04, 0.65, 0.87)),
}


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
                r, g, b, metal, rough, *opacity = json.loads(
                    (SCRATCH / "finishes.json").read_text()
                )[name]
                mat = material(name, (r, g, b))
                shader = mat.node_tree.nodes.get("Principled BSDF")
                shader.inputs["Metallic"].default_value = metal
                shader.inputs["Roughness"].default_value = rough
                shader.inputs["Alpha"].default_value = opacity[0] if opacity else 1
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


def photograph(scene, objects, name, direction, resolution, padding=1.12):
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
    scene.camera.data.ortho_scale = max(w, h * width / height) * padding
    scene.render.resolution_x, scene.render.resolution_y = resolution
    scene.render.filepath = str(SCRATCH / (name + ".png"))
    bpy.ops.render.render(write_still=True)


def instantiate(records):
    return [instance(part["id"], Matrix(part["transform"])) for part in records]


def clear(objects):
    for obj in objects:
        bpy.data.objects.remove(obj, do_unlink=True)


def featured_views(scene, review):
    featured = json.loads((SCRATCH / "featured.json").read_text(encoding="utf8"))
    for name, records in featured.items():
        objects = instantiate(records)
        photograph(scene, objects, name, VIEWS[name][0], (384, 216))
        if review:
            for index, view in enumerate(VIEWS[name]):
                photograph(scene, objects, f"review-{name}-{index}", view, (768, 412), 1.16)
        clear(objects)


def material(name, color, emission=0):
    result = bpy.data.materials.new(name)
    result.use_nodes = True
    shader = result.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*color, 1)
    shader.inputs["Roughness"].default_value = 0.8
    shader.inputs["Emission Color"].default_value = (*color, 1)
    shader.inputs["Emission Strength"].default_value = emission
    return result


def prop(name, at, size, surface):
    bpy.ops.mesh.primitive_cube_add(size=1, location=godot_to_blender(at))
    obj = bpy.context.object
    obj.name = name
    obj.scale = (size[0], size[2], size[1])
    obj.data.materials.append(surface)
    return obj


def stage_cards(scene):
    cards = json.loads((SCRATCH / "stage_cards.json").read_text(encoding="utf8"))
    scene.render.film_transparent = False
    scene.cycles.samples = 24
    concrete = material("Pale workshop mat", (0.43, 0.49, 0.52))
    black = material("Graphite paint", (0.047, 0.059, 0.068))
    white = material("White paint", (0.85, 0.89, 0.89))
    line = material("Green target", (0.035, 0.67, 0.15), 0.2)
    yellow = material("Yellow guide", (0.94, 0.61, 0.035))
    for name, records in cards.items():
        robot = instantiate(records)
        ground = prop("Workbench", (0.4, 0.039, 0), (12, 0.022, 12), concrete)
        accents = []
        focus = robot.copy()
        view = (1, 0.47, -1.15)
        for obj, record in zip(robot, records):
            brightness = record.get("brightness", 0)
            if brightness:
                for slot in obj.material_slots:
                    if slot.material.name == record["lens"]:
                        slot.link = "OBJECT"
                        slot.material = material("Powered LED lens", (1, 0.14, 0.008), 4 * brightness)
        if name == "finish-line":
            accents.append(prop("Asphalt lane", (0.5, 0.050, 0), (1.25, 0.001, 0.34), black))
            for column in range(2):
                for row in range(8):
                    accents.append(prop("Finish checker", (0.49 + column * 0.02, 0.051, -0.14 + row * 0.04),
                                        (0.02, 0.001, 0.04), (black, white)[(row + column) % 2]))
            for side in (-1, 1):
                accents.append(prop("White track edge", (0.5, 0.051, side * 0.167), (1.25, 0.001, 0.005), white))
            focus.extend(accents[1:17])
            view = (0.72, 0.65, -1.20)
        elif name == "raise-flag":
            for side in (-1, 1):
                accents.append(prop("Height marker post", (0.0165, 0.103, side * 0.11), (0.008, 0.106, 0.008), white))
            accents.append(prop("15.5 cm target", (0.0165, 0.155, 0), (0.004, 0.004, 0.22), line))
            focus.extend(accents)
            view = (0.79, 0.24, 1.35)
        elif name == "wall-brake":
            for x in (0.69, 0.74):
                accents.append(prop("Braking-zone line", (x, 0.0505, 0), (0.004, 0.001, 0.27), yellow))
            for side in (-1, 1):
                accents.append(prop("Braking-zone edge", (0.715, 0.0505, side * 0.135), (0.054, 0.001, 0.004), yellow))
            view = (-0.33, 0.52, -1.25)
        photograph(scene, focus, "stage-" + name, view, (960, 540), 1.20)
        clear(robot + accents + [ground])


if __name__ == "__main__":
    scene = setup()
    if "visual-review" in sys.argv:
        featured_views(scene, review=True)
        stage_cards(scene)
    elif "featured" in sys.argv:
        featured_views(scene, review=False)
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
