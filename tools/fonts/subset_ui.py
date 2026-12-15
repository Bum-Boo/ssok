#!/usr/bin/env python3
"""Regenerate the five bundled SSOK UI fonts from pinned source files."""

from __future__ import annotations

import argparse
from hashlib import sha256
from io import BytesIO
from pathlib import Path
import zlib
from zipfile import ZipFile

from fontTools import subset
from fontTools.pens.t2CharStringPen import T2CharStringPen
from fontTools.pens.transformPen import TransformPen
from fontTools.ttLib import TTFont

from subset_cjk import PROJECT, legacy_han_and_hangul, repository_codepoints


PRETENDARD_URL = "https://github.com/orioncactus/pretendard/releases/download/v1.3.9/Pretendard-1.3.9.zip"
JETBRAINS_URL = "https://github.com/JetBrains/JetBrainsMono/releases/download/v2.304/JetBrainsMono-2.304.zip"
PRETENDARD_SHA256 = "04be351a74d6bf7d60c480a3087e51d185485d35a52023142af1df19eb8c428a"
JETBRAINS_SHA256 = "6f6376c6ed2960ea8a963cd7387ec9d76e3f629125bc33d1fdcd7eb7012f7bbf"
CJK_SHA256 = "009aeba952917c892442403e065508c8d2a67a0c8d5f18eaf10d145f0bc2f87d"
CJK_BASE = "ca3caaec889fa987bed2f8d8a50bd56d6647326b:assets/fonts/SsokSans-Regular.otf"
OUTPUT = PROJECT / "assets/fonts"

HANGUL = range(0xAC00, 0xD7A4)
UI_RANGES = (
    (0x20, 0x24F), (0x1100, 0x11FF), (0x2000, 0x206F), (0x20A0, 0x20CF),
    (0x2190, 0x21FF), (0x3130, 0x318F), (0xA960, 0xA97F), (0xD7B0, 0xD7FF),
)
JAMO_RANGES = ((0x1100, 0x11FF), (0xA960, 0xA97F), (0xD7B0, 0xD7FF))
CJK_RANGES = (
    (0x2E80, 0x302A), (0x3030, 0x30FF), (0x31C0, 0x31FF), (0x3400, 0x4DBF),
    (0x4E00, 0x9FFF), (0xF900, 0xFAFF), (0xFE10, 0xFE1F), (0xFE30, 0xFE4F),
    (0xFF01, 0xFF9F), (0xFFE0, 0xFFE6), (0x20000, 0x323AF),
)


def checked_bytes(path: Path, digest: str) -> bytes:
    data = path.read_bytes()
    if sha256(data).hexdigest() != digest:
        raise SystemExit(f"Source checksum mismatch: {path}")
    return data


def is_cjk(point: int) -> bool:
    return any(first <= point <= last for first, last in CJK_RANGES)


def rename(font: TTFont, family: str, weight: str) -> None:
    postscript = f"{family.replace(' ', '')}-{weight}"
    names = {1: family, 2: weight, 3: postscript, 4: f"{family} {weight}",
             6: postscript, 16: family, 17: weight, 18: f"{family} {weight}"}
    for record in font["name"].names:
        if record.nameID in names:
            record.string = names[record.nameID].encode(record.getEncoding())
    if "CFF " in font:
        cff = font["CFF "].cff
        cff.fontNames[0] = postscript
        top = cff.topDictIndex[0]
        top.FamilyName, top.FullName = family, f"{family} {weight}"
        for index, dictionary in enumerate(getattr(top, "FDArray", [])):
            dictionary.FontName = f"{postscript}-{index}"


def subset_font(font: TTFont, points: set[int], features: list[str], *, keep_hints: bool = False) -> None:
    options = subset.Options()
    options.layout_features = features
    options.name_IDs = ["*"]
    options.hinting = keep_hints
    subsetter = subset.Subsetter(options=options)
    subsetter.populate(unicodes=points)
    subsetter.subset(font)


def write_notice(archive: ZipFile, name: str, path: Path) -> None:
    notice = archive.read(name).decode("utf-8-sig").splitlines()
    path.write_text("\n".join(line.rstrip() for line in notice) + "\n", encoding="utf-8", newline="\n")


def add_jamo(font: TTFont, cjk: TTFont) -> None:
    """Preserve standalone conjoining jamo, which the Pretendard release does not encode."""
    cmap = font.getBestCmap()
    source_map = cjk.getBestCmap()
    glyphs = cjk.getGlyphSet()
    scale = font["head"].unitsPerEm / cjk["head"].unitsPerEm
    cff = font["CFF "].cff
    top = cff.topDictIndex[0]
    strings = top.CharStrings
    next_cid = max(int(name[3:]) for name in top.charset[1:]) + 1
    selector = top.FDSelect.gidArray[0]
    for first, last in JAMO_RANGES:
        for point in range(first, last + 1):
            if point in cmap or point not in source_map:
                continue
            source = source_map[point]
            width, bearing = cjk["hmtx"].metrics[source]
            width, bearing = round(width * scale), round(bearing * scale)
            pen = T2CharStringPen(width, None)
            glyphs[source].draw(TransformPen(pen, (scale, 0, 0, scale, 0, 0)))
            name = f"cid{next_cid:05d}"
            next_cid += 1
            index = strings.charStringsIndex
            strings.charStrings[name] = len(index)
            index.append(pen.getCharString(private=top.FDArray[selector].Private, globalSubrs=cff.GlobalSubrs))
            top.FDSelect.gidArray.append(selector)
            top.charset.append(name)
            font["hmtx"].metrics[name] = (width, bearing)
            for table in font["cmap"].tables:
                if table.isUnicode() and table.format in {4, 12}:
                    table.cmap[point] = name
    font.setGlyphOrder(top.charset)
    top.CIDCount = max(top.CIDCount, next_cid)


def build(pretendard: Path, jetbrains: Path, cjk: Path, output: Path) -> None:
    ks_hangul, _ = legacy_han_and_hangul()
    used_points = repository_codepoints()
    common_hangul = ks_hangul | (used_points & set(HANGUL))
    ui_points = {point for point in used_points if not is_cjk(point) and point not in HANGUL}
    ui_points.update(range(0x2460, 0x2464))
    for first, last in UI_RANGES:
        ui_points.update(range(first, last + 1))
    cjk_bytes = checked_bytes(cjk, CJK_SHA256)
    output.mkdir(parents=True, exist_ok=True)
    with ZipFile(BytesIO(checked_bytes(pretendard, PRETENDARD_SHA256))) as archive:
        for weight in ("Regular", "Medium", "Bold"):
            filename = f"Pretendard-{weight}.otf"
            with TTFont(BytesIO(archive.read(f"public/static/{filename}")), recalcTimestamp=False) as font:
                hangul = set(HANGUL) if weight == "Regular" else common_hangul
                rename(font, "Ssok UI", weight)  # Pretendard is a Reserved Font Name under OFL.
                subset_font(font, ui_points | hangul, ["ccmp", "locl", "kern", "mark", "mkmk", "tnum", "liga"])
                if weight == "Regular":
                    with TTFont(BytesIO(cjk_bytes)) as source:
                        add_jamo(font, source)
                font.save(output / filename)
        write_notice(archive, "LICENSE.txt", output / "Pretendard-OFL.txt")

    with ZipFile(BytesIO(checked_bytes(jetbrains, JETBRAINS_SHA256))) as archive:
        filename = "JetBrainsMono-Regular.ttf"
        with TTFont(BytesIO(archive.read(f"fonts/ttf/{filename}")), recalcTimestamp=False) as font:
            subset_font(font, set(range(0x20, 0x100)), ["kern", "mark", "mkmk"], keep_hints=True)
            font.save(output / filename)
        write_notice(archive, "OFL.txt", output / "JetBrainsMono-OFL.txt")

    with TTFont(BytesIO(cjk_bytes), recalcTimestamp=False) as font:
        points = {point for point in font.getBestCmap() if is_cjk(point)}
        rename(font, "Ssok CJK", "Regular")
        subset_font(font, points, ["ccmp", "locl", "mark", "mkmk", "vert", "vrt2"])
        font.save(output / "SsokCJK-Regular.otf")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--pretendard", type=Path, required=True, help=PRETENDARD_URL)
    parser.add_argument("--jetbrains", type=Path, required=True, help=JETBRAINS_URL)
    parser.add_argument("--cjk", type=Path, required=True, help=f"Extract with Git object {CJK_BASE}")
    parser.add_argument("--output", type=Path, default=OUTPUT)
    args = parser.parse_args()
    build(args.pretendard, args.jetbrains, args.cjk, args.output)
    total_raw = total_zlib = 0
    for path in sorted(args.output.iterdir()):
        if path.suffix not in {".otf", ".ttf"} or path.name == "SsokSans-Regular.otf":
            continue
        data = path.read_bytes()
        raw, compressed = len(data), len(zlib.compress(data, 9))
        print(f"{path.name}: {raw:,} raw, {compressed:,} zlib")
        total_raw += raw
        total_zlib += compressed
    print(f"Total: {total_raw:,} raw, {total_zlib:,} zlib")
    if total_raw > 4_000_000:
        raise SystemExit("Font stack exceeds 4,000,000 bytes")


if __name__ == "__main__":
    main()
