"""Publish the featured PNGs, stage JPEGs and two review sheets from Blender renders."""

import argparse
from pathlib import Path
from shutil import copyfile

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
ROBOTS = {
    "arm": "SSOK Arm",
    "rover": "SSOK Rover",
    "pup": "SSOK Pup",
    "claw-crane": "SSOK Claw Crane",
    "dash": "SSOK Dash",
}
STAGES = {
    "lab": "Stage 1  /  Light the Rover's eye",
    "finish-line": "Stages 2 and 5  /  Cross the finish line",
    "raise-flag": "Stage 3  /  Raise the gripper",
    "wall-brake": "Stage 4  /  Brake before the wall",
}
INK = "#1b2930"
MUTED = "#4a606a"
THUMBNAIL_BG = "#eaf0ee"


def title(sheet, point, text, size, color=INK):
    ImageDraw.Draw(sheet).text(point, text, font=ImageFont.load_default(size=size), fill=color)


def preset_sheet(scratch):
    sheet = Image.new("RGB", (2384, 2376), "#f7f9f8")
    title(sheet, (24, 18), "SSOK robot lineup", 44)
    for index, heading in enumerate(("Front three-quarter", "Side", "Rear three-quarter")):
        title(sheet, (24 + 784 * index, 74), heading, 24, MUTED)
    for row, (key, label) in enumerate(ROBOTS.items()):
        top = 113 + row * 450
        title(sheet, (24, top), label, 25)
        for index in range(3):
            with Image.open(scratch / f"review-{key}-{index}.png") as source:
                sheet.paste(THUMBNAIL_BG, (24 + index * 784, top + 32, 792 + index * 784, top + 444))
                sheet.paste(source, (24 + index * 784, top + 32), source.getchannel("A"))
    return sheet


def stage_sheet(stage_art):
    sheet = Image.new("RGB", (1992, 1255), "#f7f9f8")
    title(sheet, (24, 18), "Beginner stage cards", 44)
    for index, (key, label) in enumerate(STAGES.items()):
        left = 24 + index % 2 * 984
        top = 78 + index // 2 * 584
        title(sheet, (left, top), label, 24)
        with Image.open(stage_art / f"{key}.jpg") as image:
            sheet.paste(image, (left, top + 34))
    return sheet


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("scratch", type=Path)
    args = parser.parse_args()
    scratch = args.scratch
    evidence = ROOT / "docs/evidence/robot_lineup_v2_visuals"
    evidence.mkdir(parents=True, exist_ok=True)
    (evidence / ".gdignore").touch()
    for key in ROBOTS:
        copyfile(scratch / f"{key}.png", ROOT / "assets/featured_robots" / f"{key}.png")
    stages = ROOT / "assets/stages/art"
    for key in STAGES:
        with Image.open(scratch / f"stage-{key}.png") as source:
            source.convert("RGB").save(stages / f"{key}.jpg", quality=88, optimize=True)
    preset_sheet(scratch).save(evidence / "presets_review.png", optimize=True)
    stage_sheet(stages).save(evidence / "stage_cards_review.png", optimize=True)


if __name__ == "__main__":
    main()
