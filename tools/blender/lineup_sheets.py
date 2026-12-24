"""Lay out Blender studio renders at print-review resolution (Pillow, Python 3)."""

import json
import sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
SOURCE, OUT = map(Path, sys.argv[1:3])
OUT.mkdir(parents=True, exist_ok=True)
DATA = json.loads((SOURCE / "ports.json").read_text())
CAT = json.loads(
    (ROOT / "assets/construction_kit/catalog.json").read_text(encoding="utf8")
)
NEW = [p["id"] for p in CAT["parts"] if p["geometry"]["type"] == "lineup"]
OLD = [
    "kit_motor_12",
    "kit_motor_35",
    "kit_weight_100",
    "kit_weight_300",
    "kit_env_cup",
    "stage_wall",
]
PAPER = "#f5f3ec"
INK = "#182b2c"
ACCENT = "#116762"
FONT = ROOT / "assets/fonts/Pretendard-Regular.otf"


def text(d, xy, label, size, color=INK):
    d.text(xy, label, font=ImageFont.truetype(str(FONT), size), fill=color, anchor="lt")


def sheet(size, title, subtitle):
    im = Image.new("RGB", size, PAPER)
    d = ImageDraw.Draw(im)
    text(d, (38, 31), title, 46)
    text(d, (41, 94), subtitle, 21, ACCENT)
    d.line((38, 138, size[0] - 38, 138), fill=INK, width=2)
    return im, d


def photo(im, id, box):
    x, y, w, h = box
    shot = Image.open(SOURCE / (id + ".png")).convert("RGBA")
    shot = shot.crop(shot.getchannel("A").getbbox())
    shot.thumbnail((w, h), Image.Resampling.LANCZOS)
    im.paste(
        shot, (round(x + (w - shot.width) / 2), round(y + (h - shot.height) / 2)), shot
    )


def module_sheet():
    im, d = sheet(
        (1740, 2522),
        "SSOK   /   Module catalog",
        "14 interchangeable parts     ·     Front and reverse views     ·     20 mm workshop system",
    )
    for i, id in enumerate(NEW):
        x, y = 40 + i % 2 * 840, 163 + i // 2 * 335
        text(d, (x, y), DATA[id]["name"], 26)
        text(
            d,
            (x, y + 39),
            id + "    /    " + str(DATA[id]["triangles"]) + " tris",
            17,
            ACCENT,
        )
        photo(im, id + "-front", (x + 6, y + 82, 483, 224))
        photo(im, id + "-rear", (x + 510, y + 106, 278, 174))
        d.line((x, y + 322, x + 800, y + 322), fill="#c7d1cb")
    im.save(OUT / "modules.png", optimize=True)


def comparison():
    im, d = sheet(
        (1740, 1432),
        "SSOK   /   Workshop refits",
        "Original and revised meshes at the same camera angle     ·     Six existing catalog IDs",
    )
    for i, id in enumerate(OLD):
        x, y = 40 + i % 2 * 840, 168 + i // 2 * 414
        text(d, (x, y), DATA[id]["name"], 27)
        text(d, (x, y + 42), id, 17, ACCENT)
        for j, (prefix, label) in enumerate([("base-", "Before"), ("", "After")]):
            px = x + j * 410
            photo(im, prefix + id + "-front", (px + 10, y + 90, 376, 220))
            text(d, (px + 12, y + 332), label, 18, ACCENT)
        d.line((x, y + 388, x + 800, y + 388), fill="#c7d1cb")
    im.save(OUT / "refits.png", optimize=True)


def machines():
    specs = json.loads((SOURCE / "assembly-ports.json").read_text())
    im, d = sheet(
        (2400, 1600),
        "SSOK   /   Robot proportions",
        "Mechanical port studies     ·     Separate catalog instances     ·     Each view fitted independently",
    )
    for i, m in enumerate(specs):
        row = 0 if i < 2 else 1
        w = 1150 if row == 0 else 768
        x = 40 + (i if row == 0 else i - 2) * w
        y = 176 + row * 700
        text(d, (x, y), m["name"], 32)
        text(
            d,
            (x, y + 50),
            f"{len(m['parts'])} modules    /    {len(m['links'])} port mates",
            20,
            ACCENT,
        )
        photo(im, m["name"], (x + 15, y + 95, w - 50, 535))
        d.line((x, y + 655, x + w - 38, y + 655), fill="#c7d1cb")
    im.save(OUT / "assemblies.png", optimize=True)


module_sheet()
comparison()
machines()
