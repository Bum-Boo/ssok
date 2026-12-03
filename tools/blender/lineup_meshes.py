"""SSOK manufactured units. Dimensions here are millimetres in Godot part space."""

import json
import math
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from make_parts import (
    add_box,
    add_cylinder,
    apply_bevel,
    export_part,
    godot_to_blender,
    join_parts,
)
from part_materials import configure_material

ROOT = Path(__file__).resolve().parents[2]
TAU = math.tau
STEEL, INK, GREEN, WHITE, AMBER, RUBBER = (
    "DetailSteel",
    "DetailGraphite",
    "DetailTeal",
    "Shell",
    "DetailAmber",
    "Rubber",
)
MATS = {}


class Stock:
    def __init__(self):
        self.pieces = []

    def mat(self, name):
        if name not in MATS:
            MATS[name] = configure_material(name)
        return MATS[name]

    def box(self, name, center, size, finish, bevel=0):
        obj = add_box(name, center, size, self.mat(finish))
        if bevel:
            apply_bevel(obj, bevel, 1)
        self.pieces.append(obj)
        return obj

    def loft(self, name, rings, finish, closed=False):
        width = len(rings[0])
        faces = []
        for row in range(len(rings) if closed else len(rings) - 1):
            a, b = row * width, (row + 1) % len(rings) * width
            faces.extend(
                (a + i, a + (i + 1) % width, b + (i + 1) % width, b + i)
                for i in range(width)
            )
        if not closed:
            faces.extend(
                (
                    tuple(reversed(range(width))),
                    tuple(range(len(rings) * width - width, len(rings) * width)),
                )
            )
        data = bpy.data.meshes.new(name)
        data.from_pydata(
            [godot_to_blender(v) for ring in rings for v in ring], [], faces
        )
        bm = bmesh.new()
        bm.from_mesh(data)
        bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
        bm.to_mesh(data)
        bm.free()
        obj = bpy.data.objects.new(name, data)
        bpy.context.collection.objects.link(obj)
        obj.data.materials.append(self.mat(finish))
        self.pieces.append(obj)
        return obj

    def lathe(self, name, center, axis, profile, finish, n=24, bore=True):
        rings = []
        for height, radius in profile:
            ring = []
            for i in range(n):
                u, v = radius * math.cos(TAU * i / n), radius * math.sin(TAU * i / n)
                xyz = {"X": (height, u, v), "Y": (u, height, v), "Z": (u, v, height)}[
                    axis
                ]
                ring.append(tuple(a + b for a, b in zip(center, xyz)))
            rings.append(ring)
        return self.loft(name, rings, finish, bore)

    def prism(self, name, outline, z0, z1, finish, bevel=0):
        obj = self.loft(
            name, [[(x, y, z) for x, y in outline] for z in (z0, z1)], finish
        )
        if bevel:
            apply_bevel(obj, bevel, 1)
        return obj

    def cut(self, target, cutter):
        bpy.context.view_layer.objects.active = target
        modifier = target.modifiers.new("Machined relief", "BOOLEAN")
        modifier.operation, modifier.solver, modifier.object = (
            "DIFFERENCE",
            "EXACT",
            cutter,
        )
        bpy.ops.object.modifier_apply(modifier=modifier.name)

    def remove(self, obj):
        self.pieces.remove(obj)
        bpy.data.objects.remove(obj, do_unlink=True)

    def bore(self, obj, center, r, d, axis, n=16):
        tool = add_cylinder("drill", center, r, d, axis, self.mat(STEEL), n)
        self.cut(obj, tool)
        bpy.data.objects.remove(tool, do_unlink=True)

    def opening(self, obj, center, size, bevel=0):
        tool = self.box("Pocket cutter", center, size, STEEL, bevel)
        self.cut(obj, tool)
        self.remove(tool)

    def collar(self, name, center, axis, r, d, bore, finish, n=20):
        return self.lathe(
            name,
            center,
            axis,
            [
                (-d / 2, bore),
                (-d / 2, r - 0.7),
                (-d / 2 + 0.6, r),
                (d / 2 - 0.6, r),
                (d / 2, r - 0.7),
                (d / 2, bore),
            ],
            finish,
            n,
        )

    def screw(self, center, axis, r=2):
        return self.lathe(
            "Socket head",
            center,
            axis,
            [(-0.4, r), (0.6, r * 0.92), (0.6, r * 0.42), (-0.1, r * 0.42)],
            STEEL,
            6,
            False,
        )

    def mount_rings(self, p):
        for h in p["holes"]:
            pos = [v * 1000 for v in h["position"]]
            axis = h["normal"].index(1)
            self.collar(
                "Machined mounting flange",
                pos,
                "XYZ"[axis],
                5.2,
                h["thickness_m"] * 1000,
                2,
                STEEL,
                16,
            )


def servo(s, p):
    body = s.box("Die-cast electronics case", (0, 0, 0), (34, 40, 22), INK, 2.8)
    # Blind bores in the housing stop at the inside face of the bottom flange.
    for x in [-10, 10]:
        s.bore(body, (x, -18, 0), 2, 7, "Y")
    for side in [-1, 1]:
        cap = s.box("Insulating cap", (0, side * 15, 0), (35, 4, 23), GREEN, 1.1)
        if side < 0:
            for x in [-10, 10]:
                s.bore(cap, (x, -16, 0), 2, 10, "Y")
        wing = s.box("Through mounting ear", (side * 20, 0, 0), (14, 10, 24), INK, 1.1)
        s.bore(wing, (side * 20, 0, 0), 2, 26, "Z")
        for y in [-9, -5, -1, 3]:
            s.box("Cooling fin", (side * 16, y, 0), (4, 1.5, 23), STEEL, 0.5)
    s.collar("Splined drive horn", (0, 8, 14.5), "Z", 10, 7, 2.2, GREEN)
    s.collar("Machined hub", (0, 8, 16), "Z", 5.5, 4, 2.2, STEEL)
    s.collar("Idler race", (0, 8, -12), "Z", 8, 4, 3.5, STEEL)
    for x in [-11, 11]:
        for y in [-12, 15]:
            s.screw((x, y, 11), "Z", 1.8)
    for x in [-5, 5]:
        s.box("Harness socket", (x, 19, -3), (7, 4, 6), INK, 0.8)
        s.box("Terminal", (x, 21, -3), (4, 0.6, 2), AMBER)


def link(s, p):
    half = int(p["id"].split("_")[-1]) / 2
    outline = [
        (-8, -half - 7),
        (-3, -half - 10),
        (3, -half - 10),
        (9, -half - 6),
        (11, -half),
        (8, -half + 10),
        (7, half - 10),
        (11, half),
        (9, half + 6),
        (3, half + 10),
        (-3, half + 10),
        (-9, half + 6),
        (-11, half),
        (-8, half - 10),
        (-7, -half + 10),
        (-11, -half),
    ]
    plate = s.prism("Forged link web", outline, -2.5, 2.5, "ChassisMetal", 0.8)
    for sign in [-1, 1]:
        y = half * sign
        s.bore(plate, (0, y, 0), 4, 10, "Z")
        for x in [-7, 7]:
            s.bore(plate, (x, y, 0), 1.1, 10, "Z", 8)
        s.collar("Horn registration land", (0, y, 0), "Z", 6.4, 5, 4, GREEN, 12)
        rail = s.box(
            "Folded return", (sign * 7, 0, 4), (2.2, 2 * half - 14, 7), GREEN, 0.9
        )
        s.opening(plate, (0, sign * 20, 0), (8, 8, 16), 2)
    tab = s.box("Transverse end flange", (0, half + 8, 6), (12, 4, 8), STEEL)
    s.bore(tab, (0, half + 8, 6.5), 2, 7, "Y", 10)
    for y in [-30, -10, 10, 30]:
        s.bore(plate, (0, y, 0), 2, 10, "Z", 12)


def turntable(s, p):
    s.lathe(
        "Fixed bearing shoe",
        (0, 0, 0),
        "Y",
        [(-9, 4), (-9, 49), (-7, 54), (-4, 54), (-3, 49), (-3, 4)],
        INK,
        32,
    )
    s.collar("Exposed bearing race", (0, -1.5, 0), "Y", 52, 3, 42, STEEL, 20)
    lid = s.lathe(
        "Rotating platter",
        (0, 0, 0),
        "Y",
        [(3, 4), (3, 57), (5, 60), (8, 60), (9, 58), (9, 4)],
        GREEN,
        32,
    )
    s.opening(lid, (0, 6, -57), (12, 12, 15), 2)
    for h in p["holes"]:
        s.bore(lid, [v * 1000 for v in h["position"]], 2, 12, "Y")
    s.collar("Hub seat", (0, 8, 0), "Y", 8, 2, 4, STEEL, 12)
    for i in range(6):
        a = (i + 0.5) * TAU / 6
        s.screw((49 * math.cos(a), 9.1, 49 * math.sin(a)), "Y", 2.7)


def gripper(s, p):
    base = s.prism(
        "Drive bridge",
        [
            (-21, -19),
            (21, -19),
            (26, -12),
            (28, 7),
            (23, 16),
            (10, 19),
            (-10, 19),
            (-23, 16),
            (-28, 7),
            (-26, -12),
        ],
        -6,
        6,
        INK,
        2,
    )
    for x in [-10, 10]:
        s.bore(base, (x, -11, 0), 2, 18, "Z")
    for i in [-1, 1]:
        x = i * 17
        s.collar("Pinion cover", (x, 8, 5), "Z", 10, 4, 4, GREEN)
        s.collar("Pivot spindle", (x, 8, 7), "Z", 4.7, 4, 1.6, STEEL)
        for j in range(4):
            s.box(
                "Gear cover flute",
                (x + (j - 1.5) * 3, -2, 6),
                (1.3, 3, 1.8),
                AMBER,
                0.3,
            )
    s.box("Gearbox seam", (0, 9, 6), (10, 14, 1.5), STEEL, 1)


def jaw(s, p):
    outline = [
        (-8, -1),
        (-6, -6),
        (0, -8),
        (6, -5),
        (9, 0),
        (8, 9),
        (14, 24),
        (13, 38),
        (8, 44),
        (3, 44),
        (2, 37),
        (5, 29),
        (4, 23),
        (-4, 12),
    ]
    blank = s.prism("Forged curved jaw", outline, -3, 3, "ChassisMetal", 1)
    s.bore(blank, (0, 0, 0), 4, 12, "Z")
    s.collar("Double sided pivot", (0, 0, 0), "Z", 7.2, 8, 4, GREEN)
    s.prism(
        "Elastomer contact insert",
        [(2, 26), (6, 26), (6, 41), (3, 44), (1, 44)],
        -4,
        4,
        RUBBER,
        0.65,
    )
    for y in range(28, 43, 3):
        s.box("Contact rib", (1, y, 0), (2, 1.5, 8), INK, 0.5)


def foot(s, p):
    pad = s.lathe(
        "Damped rubber dome",
        (0, 0, 0),
        "Y",
        [
            (-10, 2),
            (-9.4, 5),
            (-7.7, 8.5),
            (-5, 10.8),
            (-1.5, 12),
            (1.5, 12),
            (3.5, 10),
            (4.5, 7),
        ],
        RUBBER,
        16,
        False,
    )
    s.bore(pad, (0, 5, 0), 2, 4, "Y")
    s.collar("Thread insert", (0, 7, 0), "Y", 7, 6, 2, STEEL, 12)
    s.lathe(
        "Molded bead", (0, 1, 0), "Y", [(-1, 10), (-1, 12), (1, 12), (1, 10)], INK, 16
    )


def wheel(s, p):
    s.lathe(
        "Tire sidewall",
        (0, 0, 0),
        "Z",
        [(-9, 29), (-9, 35), (-7.3, 39.5), (6.8, 39.5), (9, 35), (9, 29)],
        RUBBER,
        32,
    )
    s.collar("Beadlock", (0, 0, 0), "Z", 30.4, 17, 26, GREEN, 32)
    s.collar("Axle sleeve", (0, 0, 0), "Z", 10, 20, 4, STEEL, 24)
    for i in range(6):
        a = i * TAU / 6

        def rotate(x, y):
            return (
                x * math.cos(a) - y * math.sin(a),
                x * math.sin(a) + y * math.cos(a),
            )

        s.prism(
            "Swept spoke",
            [
                rotate(x, y)
                for x, y in [(7, -3), (17, -2), (28, 3), (28, 8), (17, 4), (7, 3)]
            ],
            -5.5,
            5.5,
            "ChassisMetal",
            0.8,
        )
    for i in range(16):
        a = i * TAU / 16
        for sign in [-1, 1]:
            rings = []
            for z, offset in [(0, 0), (sign * 9, 0.085)]:
                ring = []
                for r, d in [
                    (38, -0.075),
                    (44, -0.065),
                    (45, 0),
                    (44, 0.065),
                    (38, 0.075),
                ]:
                    angle = a + d + offset
                    ring.append((r * math.cos(angle), r * math.sin(angle), z))
                rings.append(ring)
            s.loft("Chevron grouser", rings, INK)


def mast(s, p):
    foot = s.box("Flared base", (0, -36, 0), (34, 4, 22), INK, 1.2)
    for x in [-10, 10]:
        s.bore(foot, (x, -36, 0), 2, 8, "Y")
    column = s.prism(
        "Cable channel",
        [(-8, -35), (8, -35), (6, -25), (4, 19), (-5, 19), (-6, -25)],
        -5,
        5,
        GREEN,
        1.2,
    )
    for y in [-18, -4, 10]:
        s.opening(column, (0, y, 0), (4, 8, 20), 1.4)
    lamp = s.box("Centre lamp bracket", (0, -17, 9), (35, 14, 4), INK, 1)
    s.bore(lamp, (-10, -17, 9), 2, 10, "Z")
    s.box("Lamp bracket stand-off", (0, -11, 6), (13, 4, 6), INK, .6)
    head = s.box("Sensor mounting panel", (0, 29, 0), (68, 19, 4), INK, 2)
    for x in [-10, 10, 30]:
        s.bore(head, (x, 29, 0), 2, 10, "Z")
    for x in [-13, 13]:
        s.collar("Recessed sensor bezel", (x, 29, -5), "Z", 11, 5, 8.5, STEEL)
    s.box("Protective visor", (0, 40, -2), (60, 4, 23), WHITE, 1.5)
    for x in [-27, 27]:
        s.collar("Lamp socket", (x, 21, -2), "Z", 3.7, 4, 1.7, AMBER, 12)


def canopy(s, p):
    id = p["id"]
    w, h, l = [1000 * v for v in p["size"]]
    if id == "shell_arm_base":
        sh = s.lathe(
            "Cable shroud",
            (0, 0, 0),
            "Y",
            [
                (0, 58),
                (0, 64),
                (3, 68),
                (7, 68),
                (16, 65),
                (20, 61),
                (20, 58),
                (16, 60),
                (7, 63),
                (3, 62),
            ],
            WHITE,
            48,
        )
        s.opening(sh, (0, 5, -65), (18, 12, 21), 2)
        s.collar("Service rim", (0, 20, 0), "Y", 62, 3, 58, GREEN, 48)
        for i in range(5):
            a = (i - 2) * 0.16
            s.screw((63 * math.sin(a), 13.5, 63 * math.cos(a)), "Y", 2)
    else:
        # Sections taper both in plan and in elevation. The undercut is formed by
        # an inner skin so the sensor and board windows look into a hollow cover.
        profiles = {
            "shell_rover_deck": [
                (0, 0.65, 0.29),
                (0.11, 0.92, 0.53),
                (0.34, 1, 1),
                (0.75, 1, 0.94),
                (1, 0.88, 0.64),
            ],
            "shell_pup_body": [
                (0, 0.73, 0.41),
                (0.12, 0.93, 0.8),
                (0.34, 1, 1),
                (0.68, 1, 1),
                (0.9, 0.94, 0.8),
                (1, 0.72, 0.44),
            ],
            "shell_pup_head": [
                (0, 0.86, 0.88),
                (0.16, 1, 1),
                (0.72, 0.96, 0.93),
                (1, 0.7, 0.58),
            ],
            "shell_dash_nose": [
                (0, 0.24, 0.2),
                (0.12, 0.54, 0.32),
                (0.5, 0.9, 0.65),
                (0.85, 1, 1),
                (1, 0.94, 0.94),
            ],
        }

        def sections(inner):
            rings = []
            for t, xf, yf in profiles[id]:
                z = (t - 0.5) * l
                if inner:
                    z += (1 - 2 * t) * 2
                width = w * 0.5 * xf - 5 - (2 if inner else 0)
                top = (h - (8 if id == "shell_pup_head" else 0)) * yf - (
                    2 if inner else 0
                )
                bottom = -3 if inner else 2.4
                rings.append(
                    [
                        (x, y, z)
                        for x, y in [
                            (-width, bottom),
                            (-width, top * 0.52),
                            (-width * 0.92, top * 0.8),
                            (-width * 0.76, top * 0.96),
                            (-width * 0.57, top),
                            (width * 0.57, top),
                            (width * 0.76, top * 0.96),
                            (width * 0.92, top * 0.8),
                            (width, top * 0.52),
                            (width, bottom),
                        ]
                    ]
                )
            return rings

        skin = s.loft(
            "Formed exterior",
            sections(False),
            WHITE if id != "shell_dash_nose" else GREEN,
        )
        inside = s.loft("Hollow core", sections(True), INK)
        s.cut(skin, inside)
        s.remove(inside)
        if id == "shell_pup_head":
            bridge = s.box("Integral camera saddle", (0, 17, -12), (59, 7, 3), INK, 0.5)
            for x in [-10, 10]:
                s.bore(bridge, (x, 17, -12), 2, 8, "Z")
            for x in [-13, 13]:
                s.bore(skin, (x, 17, -l * 0.5), 8.2, 12, "Z", 24)
                s.collar(
                    "Sonar aperture",
                    (x, 17, -l * 0.5 - 0.3),
                    "Z",
                    10.5,
                    3,
                    8.2,
                    INK,
                    24,
                )
                ear = s.prism(
                    "Folded ear",
                    [(x * 1.35 - 5, 31), (x * 1.35 + 5, 31), (x * 1.6, 45)],
                    -6,
                    3,
                    GREEN,
                    0.7,
                )
            s.box("Chin bumper", (0, 6, -l * 0.5), (24, 3, 3), GREEN, 0.8)
        elif id == "shell_dash_nose":
            s.opening(skin, (0, 0, -l * 0.44), (18, 16, l * 0.28), 2)
            for side in [-1, 1]:
                s.prism(
                    "Canard",
                    [(side * 22, 6), (side * 42, 4), (side * 45, 6), (side * 28, 10)],
                    10,
                    35,
                    INK,
                    1,
                )
            # Spine follows the slope at two section breaks.
            s.loft(
                "Raised center stripe",
                [
                    [(x, y, z) for x, y in [(-2, t), (2, t), (2, t + 1), (-2, t + 1)]]
                    for t, z in [(h * 0.32, -0.38 * l), (h * 0.65, 0), (h, 0.35 * l)]
                ],
                AMBER,
            )
        else:
            s.opening(skin, (0, h * 0.75, 9), (w * 0.40, h, l * 0.36), 4)
            if id == "shell_rover_deck":
                s.opening(skin, (0, h * 0.65, -l * 0.32), (w * 0.32, h, 10), 2)
            for side in [-1, 1]:
                for z in [-18, -8, 2, 12, 22]:
                    s.opening(
                        skin, (side * (w * 0.5 - 6), h * 0.42, z), (18, 4, 5), 0.8
                    )
                s.box(
                    "Side rub rail",
                    (side * (w * 0.5 - 6), 6, 0),
                    (4, 4, l * 0.68),
                    GREEN,
                    1,
                )
    for hole in p["holes"]:
        if not hole["id"].startswith("mount_"):
            continue
        x, y, z = [v * 1000 for v in hole["position"]]
        reach = 25 if id == "shell_dash_nose" else 14
        if id == "shell_pup_body":
            reach = -5  # extend outward to the edge of the shell
        tab = s.box(
            "Mounting tab",
            (x - math.copysign(1, x) * reach * 0.5, y, z),
            (abs(reach) + 12, 3, 12),
            INK,
            1,
        )
        s.bore(tab, (x, y, z), 2, 8, "Y")
        # A mounting hole remains open through any overlying skin within its stock.
        if id != "shell_arm_base":
            s.bore(skin, (x, y, z), 2, 4, "Y")
        else:
            s.bore(sh, (x, y, z), 2, 4, "Y")


def motor(s, p):
    r = p["geometry"]["radius"] * 1000
    half = p["geometry"]["width"] * 500
    core = s.lathe(
        "Machined drive case",
        (0, 0, 0),
        "X",
        [
            (-half, r * 0.93),
            (-half + 2, r * 0.96),
            (half - 3, r * 0.96),
            (half, r * 0.93),
        ],
        INK,
        32,
        False,
    )
    for h in p["holes"]:
        s.bore(core, [v * 1000 for v in h["position"]], 2, half * 2 + 3, "X", 12)
    for pos in [-0.88, -0.39, -0.14, 0.11, 0.36, 0.84]:
        x = half * pos
        outer = r if abs(pos) > 0.8 else r * 0.995
        s.lathe(
            "End bell" if abs(pos) > 0.8 else "Cooling fin",
            (x, 0, 0),
            "X",
            [(-1, r * 0.91), (-1, outer), (1, outer), (1, r * 0.91)],
            GREEN if abs(pos) > 0.8 else STEEL,
            16,
        )
    s.collar("Output bearing", (half, 0, 0), "X", 9, 4, 3, STEEL, 20)
    s.lathe(
        "Drive spindle", (half, 0, 0), "X", [(0, 4), (6, 4), (7, 3.4)], STEEL, 16, False
    )
    for i in range(4):
        a = i * TAU / 4
        s.screw((half + 0.2, math.cos(a) * r * 0.68, math.sin(a) * r * 0.68), "X", 2)


def weight(s, p):
    depth = p["holes"][0]["thickness_m"] * 1000
    core = s.box("Cast counterweight", (0, 0, 0), (40, 20, depth), "ChassisMetal", 1.9)
    for x in [-10, 10]:
        s.bore(core, (x, 0, 0), 2, depth + 2, "Z")
        for sign in [-1, 1]:
            s.bore(core, (x, 0, sign * depth * 0.5), 3.5, 1.5, "Z")
    # Engrave three digits into the casting with a single inset panel.
    s.opening(core, (0, 0, depth * 0.5), (10, 8, 1.4), 0.5)
    seg = {
        "a": (0, 2, 1.6, 0.35),
        "b": (0.85, 1, 0.35, 1.8),
        "c": (0.85, -1, 0.35, 1.8),
        "d": (0, -2, 1.6, 0.35),
        "e": (-0.85, -1, 0.35, 1.8),
        "f": (-0.85, 1, 0.35, 1.8),
        "g": (0, 0, 1.6, 0.35),
    }
    for j, num in enumerate(p["id"][-3:]):
        for key in {"0": "abcdef", "1": "bc", "3": "abgcd"}[num]:
            x, y, w, h = seg[key]
            s.box(
                "Inset weight mark",
                (x + (j - 1) * 2.8, y, depth * 0.5 - 0.5),
                (w, h, 0.3),
                "DetailWhite",
            )
    for x in [-17, 17]:
        s.opening(core, (x, 0, depth * 0.5), (1.9, 13, 0.8), 0.3)


def cup(s, p):
    s.lathe(
        "Spun collection vessel",
        (0, 0, 0),
        "Y",
        [
            (0, 55),
            (2, 60),
            (8, 61),
            (146, 81),
            (151, 83),
            (160, 83),
            (164, 80),
            (164, 77),
            (158, 77),
            (10, 56),
            (5, 53),
        ],
        "ChassisMetal",
        24,
        False,
    )
    s.collar("Rolled lip", (0, 155, 0), "Y", 84, 6, 78, GREEN, 24)
    s.lathe(
        "Foot bead", (0, 5, 0), "Y", [(-2, 57), (-2, 61.6), (2, 61.6), (2, 57)], INK, 24
    )
    for i in range(4):
        s.box(
            "Fill graduations",
            (0, 36 + i * 20, -(64 + i * 2.8)),
            (15 if i % 2 == 0 else 8, 1.5, 1.8),
            WHITE,
        )


def wall(s, p):
    s.box("Structural panel", (0, 0, 0), (14, 194, 590), INK, 4)
    for y in [-90, 90]:
        s.box("Extruded perimeter rail", (0, y, 0), (20, 20, 600), "ChassisMetal", 3)
    for z in [-290, 0, 290]:
        s.box("Frame stile", (0, 0, z), (20, 175, 17), STEEL, 3)
    for side in [-1, 1]:
        for center in [-145, 145]:
            s.box("Field insert", (side * 7.3, 0, center), (1.2, 144, 255), WHITE)
            for j in range(7):
                z = center - 105 + 32 * j
                rings = [
                    [
                        (side * x, y, zz)
                        for zz, y in [
                            (z - 9, -19),
                            (z + 4, -19),
                            (z + 20, 19),
                            (z + 7, 19),
                        ]
                    ]
                    for x in [8, 8.8]
                ]
                s.loft("Hazard stripe", rings, AMBER if j % 2 == 0 else INK)
        for z in [-290, 290]:
            s.lathe(
                "Fastener",
                (side * 9, 66, z),
                "X",
                [(-0.5, 3), (0.5, 3)],
                STEEL,
                6,
                False,
            )


def build(p):
    s = Stock()
    kind = p.get("kind", "wall")
    builders = {
        "turntable": turntable,
        "link": link,
        "gripper": gripper,
        "jaw": jaw,
        "contact": foot,
        "wheel": wheel,
        "mast": mast,
        "shell": canopy,
        "weight": weight,
        "environment": cup,
        "wall": wall,
    }
    builder = (
        (servo if p["id"] == "kit_servo_desk" else motor)
        if kind == "motor"
        else builders[kind]
    )
    builder(s, p)
    obj = join_parts(p["id"], s.pieces)
    # Bake all local transforms and convert the authoring millimetres to metres.
    obj.data.transform(Matrix.Scale(0.001, 4) @ obj.matrix_world)
    obj.matrix_world = Matrix.Identity(4)
    obj["ssok_part_id"] = p["id"]
    return obj


def export_lineup(obj, path):
    export_part(obj, path)
    if path.stem.startswith("kit_weight_"):
        # Legacy castings use float32(16 mm) + float32(4 mm) for their
        # envelope. Blender's six-decimal OBJ exporter loses the last bit.
        lines = path.read_text().splitlines()
        for i, line in enumerate(lines):
            fields = line.split()
            if fields and fields[0] == "v" and abs(float(fields[1])) == 0.020:
                fields[1] = format(
                    math.copysign(0.020000001415610313, float(fields[1])), ".12f"
                )
                lines[i] = " ".join(fields)
        path.write_text("\n".join(lines) + "\n")


if __name__ == "__main__":
    catalog = json.loads(
        (ROOT / "assets/construction_kit/catalog.json").read_text(encoding="utf8")
    )
    requested = set(sys.argv[sys.argv.index("--") + 1 :]) if "--" in sys.argv else set()
    for part in catalog["parts"] + [{"id": "stage_wall"}]:
        if (
            part.get("geometry", {}).get("type") != "lineup"
            and not part.get("visual_source")
            and part["id"] != "stage_wall"
        ):
            continue
        if requested and part["id"] not in requested:
            continue
        bpy.ops.object.select_all(action="SELECT")
        bpy.ops.object.delete(use_global=False)
        obj = build(part)
        folder = (
            "assets/parts"
            if part["id"] == "stage_wall"
            else "assets/construction_kit/obj"
        )
        path = ROOT / folder / (part["id"] + ".obj")
        export_lineup(obj, path)
        obj.data.calc_loop_triangles()
        print("LINEUP", part["id"], len(obj.data.loop_triangles), flush=True)
