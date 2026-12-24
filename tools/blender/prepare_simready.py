"""Prepare Item 97's visual meshes from the pinned GLBs in THIRD_PARTY_NOTICES.md.

blender --background --factory-startup --python-exit-code 1 --python tools/blender/prepare_simready.py -- /path/to/glbs
"""

import hashlib
import json
import math
from pathlib import Path
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector


ROOT = Path(__file__).resolve().parents[2]
SWITCH = "atech_button"
SOURCES = {
    SWITCH: ("ca4e449ba5c612200e4efd5a4da8e357205c44091a2ed48d245bb0f185ca7447", 0.20),
    "handTool_wrench_adjustable_a01": (
        "7c95ca1ea2f3b91dae9c9ea5657b4ed736db8f8ffd0527ad40f87ab866f00a1a", 0.022),
    "factory_nut_m4_loose": (
        "c524d06d354325708d77a926efb0d48aba50163ec83ce9a5d91404850e412ade", 0.065),
}
# The kit's opaque lid hides the source contacts and PCB. Keep the case, bezel and plunger.
FINISHES = {"black": "DetailGraphite", "glass": "DetailSteel", "gloss": "DetailTeal"}


def prepare(directory, name, digest, ratio):
    path = directory / (name + ".glb")
    if hashlib.sha256(path.read_bytes()).hexdigest() != digest:
        raise ValueError(f"Unexpected source revision: {path}")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(path), merge_vertices=True)
    meshes = [obj for obj in bpy.context.scene.objects if obj.type == "MESH"]
    combined = bmesh.new()
    finishes = list(FINISHES.values())
    for obj in meshes:
        mesh = obj.data.copy()
        mesh.transform(obj.matrix_world)
        piece = bmesh.new()
        piece.from_mesh(mesh)
        if name == SWITCH:
            for face in list(piece.faces):
                material = mesh.materials[face.material_index].name
                if material in FINISHES:
                    face.material_index = finishes.index(FINISHES[material])
                else:
                    piece.faces.remove(face)
        else:
            for face in piece.faces:
                face.material_index = 0
        bmesh.ops.delete(piece, geom=[v for v in piece.verts if not v.link_faces], context="VERTS")
        piece.to_mesh(mesh)
        combined.from_mesh(mesh)
        piece.free()
        bpy.data.meshes.remove(mesh)
    # Remove UV-split duplicates before reducing the CAD triangulation.
    bmesh.ops.remove_doubles(combined, verts=list(combined.verts), dist=1e-7)
    mesh = bpy.data.meshes.new(name)
    combined.to_mesh(mesh)
    combined.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    if name == SWITCH:
        for finish in finishes:
            mesh.materials.append(bpy.data.materials.new(finish))
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    modifier = obj.modifiers.new("Web triangle budget", "DECIMATE")
    modifier.ratio = ratio
    bpy.ops.object.modifier_apply(modifier=modifier.name)
    if name == SWITCH:
        # Atech's actuation axis is glTF +Y. The kit's front contact is Godot +Z.
        mesh.transform(Matrix.Rotation(math.pi / 2, 4, "X"))
        out = ROOT / "assets/construction_kit/obj/atech_button.obj"
    else:
        # Blender Z is vertical. Rest the visible triangles on the desk at native scale.
        coords = [v.co for v in mesh.vertices]
        center = Vector([(min(p[i] for p in coords) + max(p[i] for p in coords)) / 2 for i in (0, 1)]
                        + [min(p.z for p in coords)])
        mesh.transform(Matrix.Translation(-center))
        out = ROOT / "assets/workbench" / (name.lower() + ".obj")
    # OBJ writes six decimals in metres. Remove faces that collapse at that precision.
    rounded = bmesh.new()
    rounded.from_mesh(mesh)
    for vertex in rounded.verts:
        vertex.co = tuple(round(value, 6) for value in vertex.co)
    for face in list(rounded.faces):
        if face.calc_area() <= 5e-13:
            rounded.faces.remove(face)
    bmesh.ops.delete(rounded, geom=[v for v in rounded.verts if not v.link_faces], context="VERTS")
    rounded.to_mesh(mesh)
    rounded.free()
    mesh.shade_smooth()
    mesh.set_sharp_from_angle(angle=math.radians(40))
    out.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.obj_export(filepath=str(out), export_selected_objects=True, export_uv=False,
                          export_normals=True, export_materials=name == SWITCH,
                          export_triangulated_mesh=True, forward_axis="NEGATIVE_Z", up_axis="Y")
    if name == SWITCH:
        # Godot binds the catalog finishes by name. Blender's Ka emits PBR import warnings.
        catalog = json.loads((ROOT / "assets/materials/catalog.json").read_text("utf-8"))["materials"]
        mtl = [f"newmtl {key}\nKd {' '.join(map(str, catalog[key]['base_color']))}\n" for key in finishes]
        out.with_suffix(".mtl").write_text("\n".join(mtl), encoding="utf-8", newline="\n")
    print(f"{out.name}: {len(mesh.polygons)} faces")


if __name__ == "__main__":
    source_dir = Path(sys.argv[sys.argv.index("--") + 1])
    for source_name, (source_hash, reduction) in SOURCES.items():
        prepare(source_dir, source_name, source_hash, reduction)
