#!/usr/bin/env python3
"""Choose what the Web title needs before its first frame.

The Web export starts from a small pack: the title's scripts, their strings in every
language, glyph subsets of the UI fonts and ICU data without the word dictionaries. The
rest arrives in the content pack while the learner is on the title (docs/BUILD.md).

    python tools/ci/web_boot.py fonts --write   # after the title's text changes
    python tools/ci/web_boot.py fonts --check
"""

from __future__ import annotations

import argparse
from dataclasses import dataclass
from pathlib import Path
import re
import struct
import sys

PROJECT = Path(__file__).resolve().parents[2]
# Scenes the app opens before the content pack is mounted. Other routes wait for it.
BOOT_SCENES = ("scenes/app.tscn", "scenes/screens/title.tscn", "scenes/screens/loading.tscn")
# Loaded by path before the content pack can be there: the CI route observer
# (?ssok_verify=1) and the title's Settings window.
# Routes past the title. Their scripts compile in the background on the title (warm_order).
WARM_SCENES = ("scenes/screens/stage_select.tscn", "scenes/main.tscn")
WARM_LIST = "web_warm.txt"
# In WARM_LIST, the scripts after this line preload the workshop geometry or depend on one that does.
WARM_GEOMETRY = "# geometry"
GEOMETRY = ("assets/meshes/", "assets/materials/", "assets/construction_kit/meshes/",
            "assets/modular_humanoid/meshes/")
BOOT_EXTRA_SCRIPTS = ("src/ui/browser_route_evidence.gd", "src/ui/settings_panel.gd")
# Loaded from computed paths, which the literal scan below cannot see.
BOOT_ASSETS = ("assets/featured_robots/arm.png", "assets/featured_robots/rover.png",
               "assets/featured_robots/pup.png", "assets/fonts/JetBrainsMono-Regular.ttf")
ICONS = "assets/icons/lucide/"
FONTS = "assets/fonts/"
BOOT_FONTS = "assets/fonts/boot/"
SUBSET_FONTS = ("Pretendard-Regular.otf", "Pretendard-Medium.otf", "Pretendard-Bold.otf", "SsokCJK-Regular.otf")
LOCALES = "assets/locales/"
ICU = "icudt_godot.dat"
SKIPPED = ("build/", "tests/", "tools/", "docs/", ".godot/")
# Drawn by the engine or typed into numeric fields without appearing in a script.
ALWAYS = "".join(chr(code) for code in range(0x20, 0x7F)) + "…·×–—‘’“”•→←↑↓✓°"

_TOKEN = re.compile(r'#[^\n]*|"""(?:\\.|[^\\])*?"""|"(?:\\.|[^"\\\n])*"|\'(?:\\.|[^\'\\\n])*\'|[A-Za-z_][A-Za-z0-9_]*')
_ESCAPE = re.compile(r'\\(u[0-9a-fA-F]{4}|U[0-9a-fA-F]{6}|.)', re.DOTALL)
_SIMPLE = {"n": "\n", "t": "\t", "r": "\r", "\\": "\\", '"': '"', "'": "'", "a": "\a", "b": "\b", "f": "\f", "v": "\v"}


def unescape(body: str) -> str:
    def replace(match: re.Match) -> str:
        code = match[1]
        if code[0] in "uU" and len(code) > 1:
            return chr(int(code[1:], 16))
        return _SIMPLE.get(code, code)
    return _ESCAPE.sub(replace, body)


def tokens(source: str) -> tuple[set[str], set[str]]:
    """Identifiers and string literals of a GDScript file, without comments."""
    names, strings = set(), set()
    for token in _TOKEN.findall(source):
        if token[0] == "#":
            continue
        if token[0] in "\"'":
            quote = 3 if token.startswith('"""') else 1
            strings.add(unescape(token[quote:-quote]))
        else:
            names.add(token)
    return names, strings


@dataclass(frozen=True)
class Boot:
    scripts: frozenset[str]
    strings: frozenset[str]
    resources: frozenset[str]
    # Named by project.godot; editor-only ones are not exported.
    optional: frozenset[str]


def project_scripts(project: Path) -> dict[str, str]:
    scripts = {}
    for path in project.rglob("*.gd"):
        name = path.relative_to(project).as_posix()
        if not name.startswith(SKIPPED):
            scripts[name] = path.read_text(encoding="utf-8")
    return scripts


def script_graph(sources: dict[str, str], parsed: dict[str, tuple[set[str], set[str]]]) -> dict[str, list[str]]:
    """The scripts each script makes GDScript compile: global classes it names, preloads, bases."""
    classes = {}
    for name, text in sources.items():
        declared = re.search(r"^class_name\s+([A-Za-z_]\w*)", text, re.MULTILINE)
        if declared:
            classes[declared[1]] = name
    return {name: sorted({classes[other] for other in parsed[name][0] if other in classes}
                         | set(re.findall(r'(?:preload\(|extends\s+)"res://([^"]+\.gd)"', text)))
            for name, text in sources.items()}


def boot_set(project: Path = PROJECT) -> Boot:
    """GDScript compiles every global class a script names, so the title loads this closure."""
    sources = project_scripts(project)
    parsed = {name: tokens(text) for name, text in sources.items()}
    graph = script_graph(sources, parsed)
    settings = (project / "project.godot").read_text(encoding="utf-8")
    configured = set(re.findall(r'res://([^"*]+)', settings))
    resources = configured | set(BOOT_SCENES) | set(BOOT_ASSETS)
    pending = [name for name in resources if name.endswith(".gd")] + list(BOOT_EXTRA_SCRIPTS)
    for scene in BOOT_SCENES:
        pending += re.findall(r'path="res://([^"]+\.gd)"', (project / scene).read_text(encoding="utf-8"))
    scripts = set()
    while pending:
        name = pending.pop()
        if name in scripts:
            continue
        if name not in sources:
            raise ValueError(f"Web boot script is missing: {name}")
        scripts.add(name)
        pending += graph[name]
    strings = set().union(*(parsed[name][1] for name in scripts))
    for value in strings:
        # Scripts and scenes named by a boot script are routes, opened once the content is there.
        if value.startswith("res://") and not value.endswith((".gd", ".tscn")) and (project / value[6:]).is_file():
            resources.add(value[6:])
        if re.fullmatch(r"[a-z0-9-]+", value) and (project / ICONS / f"{value}.svg").is_file():
            resources.add(f"{ICONS}{value}.svg")
    resources = {name for name in resources if not name.endswith(".gd")}
    optional = configured - set(BOOT_SCENES) - set(BOOT_ASSETS) - scripts
    return Boot(frozenset(scripts), frozenset(strings), frozenset(resources), frozenset(optional))


def warm_order(project: Path = PROJECT) -> list[str]:
    """The scripts of the routes past the title that the title did not compile, each after the
    scripts it depends on, so compiling them one at a time keeps every step short. Those that
    need the workshop geometry come last, after WARM_GEOMETRY."""
    sources = project_scripts(project)
    graph = script_graph(sources, {name: tokens(text) for name, text in sources.items()})
    skip = boot_set(project).scripts
    order, seen = [], set()

    def visit(name: str) -> None:
        if name in seen:
            return
        if name not in sources:
            raise ValueError(f"Route script is missing: {name}")
        seen.add(name)
        for other in graph[name]:
            visit(other)
        if name not in skip:
            order.append(name)

    for scene in WARM_SCENES:
        for name in re.findall(r'path="res://([^"]+\.gd)"', (project / scene).read_text(encoding="utf-8")):
            visit(name)
    geometry = {name for name in order
                if re.search(r'preload\("res://(?:%s)' % "|".join(map(re.escape, GEOMETRY)), sources[name])}
    while True:
        dependents = {name for name in order if name not in geometry and geometry & set(graph[name])}
        if not dependents:
            break
        geometry |= dependents
    return ([name for name in order if name not in geometry] + [WARM_GEOMETRY]
            + [name for name in order if name in geometry])


# --- Translations -----------------------------------------------------------------------

_PO_STRING = re.compile(r'"((?:\\.|[^"\\])*)"')


def _po_field(block: str, keyword: str) -> str | None:
    lines = block.split("\n")
    for index, line in enumerate(lines):
        if line.startswith(keyword + " "):
            parts = _PO_STRING.findall(line)
            for following in lines[index + 1:]:
                if not following.startswith('"'):
                    break
                parts += _PO_STRING.findall(following)
            return unescape("".join(parts))
    return None


def boot_translation(catalog: str, strings: frozenset[str] | set[str]) -> str:
    """The header and the messages a boot script can show; the full catalog replaces it later."""
    kept = []
    for block in re.split(r"\n[ \t]*\n", catalog.replace("\r\n", "\n").strip("\n")):
        message = _po_field(block, "msgid")
        if message is None or message == "" or message in strings or _po_field(block, "msgid_plural") in strings:
            kept.append(block)
    return "\n\n".join(kept) + "\n"


def translated_text(catalog: str) -> str:
    text = []
    for block in re.split(r"\n[ \t]*\n", catalog):
        for keyword in ("msgstr", "msgstr[0]", "msgstr[1]"):
            text.append(_po_field(block, keyword) or "")
    return "".join(text)


def boot_characters(project: Path = PROJECT, boot: Boot | None = None) -> set[int]:
    boot = boot or boot_set(project)
    text = [ALWAYS, *boot.strings]
    for catalog in sorted((project / LOCALES).glob("*.po")):
        text.append(translated_text(boot_translation(catalog.read_text(encoding="utf-8"), boot.strings)))
    return {ord(character) for character in "".join(text) if character >= " "}


# --- Fonts ------------------------------------------------------------------------------

def subset_font(source: Path, characters: set[int]) -> bytes:
    """Same outlines, metrics and layout rules for fewer glyphs, so text keeps its place."""
    from io import BytesIO
    from fontTools import subset
    from fontTools.ttLib import TTFont

    options = subset.Options()
    options.layout_features = ["*"]
    options.name_IDs = ["*"]
    options.name_languages = ["*"]
    options.notdef_outline = True
    options.recalc_average_width = False
    options.prune_unicode_ranges = False
    options.drop_tables = []
    with TTFont(source, recalcBBoxes=False, recalcTimestamp=False) as font:
        subsetter = subset.Subsetter(options)
        subsetter.populate(unicodes=sorted(characters))
        subsetter.subset(font)
        output = BytesIO()
        font.save(output)
    return output.getvalue()


def font_coverage(path: Path) -> set[int]:
    from fontTools.ttLib import TTFont
    with TTFont(path, lazy=True) as font:
        return set(font.getBestCmap())


def missing_glyphs(project: Path = PROJECT) -> dict[str, list[str]]:
    """Characters a boot font lacks although the full face has them."""
    wanted = boot_characters(project)
    missing = {}
    for name in SUBSET_FONTS:
        lacking = (wanted & font_coverage(project / FONTS / name)) - font_coverage(project / BOOT_FONTS / name)
        if lacking:
            missing[name] = [chr(code) for code in sorted(lacking)]
    return missing


def write_fonts(project: Path = PROJECT) -> None:
    characters = boot_characters(project)
    (project / BOOT_FONTS).mkdir(exist_ok=True)
    for name in SUBSET_FONTS:
        source = project / FONTS / name
        data = subset_font(source, characters)
        (project / BOOT_FONTS / name).write_bytes(data)
        settings = (project / FONTS / f"{name}.import").read_text(encoding="utf-8")
        target = project / BOOT_FONTS / f"{name}.import"
        if not target.exists():
            # Same rendering settings; the editor assigns the uid and imported path.
            parameters = settings[settings.index("[params]"):]
            target.write_text(f'[remap]\n\nimporter="font_data_dynamic"\ntype="FontFile"\n\n[deps]\n\n'
                              f'source_file="res://{BOOT_FONTS}{name}"\n\n{parameters}', encoding="utf-8", newline="\n")
        print(f"{name}: {source.stat().st_size} -> {len(data)} bytes")


# --- ICU --------------------------------------------------------------------------------

def trim_icu(data: bytes) -> bytes:
    """Drop the word dictionaries from Godot's ICU package (common data format 1).

    Line breaking for the four UI languages uses the rules, which stay. The dictionaries
    serve Thai, Lao, Khmer and Burmese line breaks and Chinese/Japanese word selection.
    """
    header_size, magic = struct.unpack_from("<HH", data, 0)
    if magic != 0x27DA or data[12:16] != b"CmnD" or data[16] != 1:
        raise ValueError("Unrecognized ICU data package")
    count, = struct.unpack_from("<I", data, header_size)
    table = [struct.unpack_from("<II", data, header_size + 4 + 8 * index) for index in range(count)]
    items = []
    for index, (name_offset, data_offset) in enumerate(table):
        name_end = data.index(b"\0", header_size + name_offset)
        end = table[index + 1][1] if index + 1 < count else len(data) - header_size
        items.append((data[header_size + name_offset:name_end], data[header_size + data_offset:header_size + end]))
    if [name for name, _ in items] != sorted(name for name, _ in items) or table != sorted(table, key=lambda row: row[1]):
        raise ValueError("ICU data package is not in name order")
    kept = [(name, body) for name, body in items if not name.endswith(b".dict")]
    if len(kept) == count or not kept:
        raise ValueError("ICU data package has no word dictionaries to drop")
    names = bytearray()
    name_offsets = []
    first_name = 4 + 8 * len(kept)
    for name, _ in kept:
        name_offsets.append(first_name + len(names))
        names += name + b"\0"
    cursor = first_name + len(names)
    cursor += -(header_size + cursor) % 16
    body = bytearray()
    data_offsets = []
    for _, contents in kept:
        data_offsets.append(cursor + len(body))
        body += contents
        body += b"\0" * (-len(body) % 16)
    result = bytearray(data[:header_size])
    result += struct.pack("<I", len(kept))
    for name_offset, data_offset in zip(name_offsets, data_offsets):
        result += struct.pack("<II", name_offset, data_offset)
    result += names
    result += b"\0" * (header_size + cursor - len(result))
    result += body
    return bytes(result)


# --- Pack entries -----------------------------------------------------------------------

_REMAP = re.compile(rb'^path(?:\.[a-z0-9_]+)?="res://([^"]+)"', re.MULTILINE)


def boot_entries(files: dict[str, bytes], project: Path = PROJECT) -> set[str]:
    """Names of exported pack entries that belong in the boot pack."""
    boot = boot_set(project)
    sources = set(boot.resources) | set(boot.scripts)
    sources |= {f"{BOOT_FONTS}{name}" for name in SUBSET_FONTS}
    entries = {"project.binary", ICU} | {name for name in files if name.startswith(".godot/") and name.count("/") == 1}
    for source in sorted(sources):
        found = False
        for name in (source, f"{source}.remap", f"{source}.import", source[:-3] + ".gdc" if source.endswith(".gd") else ""):
            if name in files:
                found = True
                entries.add(name)
                if name.endswith((".remap", ".import")):
                    targets = [target.decode("utf-8") for target in _REMAP.findall(files[name])]
                    if not targets or any(target not in files for target in targets):
                        raise ValueError(f"Unresolved Web boot resource: {name}")
                    entries.update(targets)
        if not found and source not in boot.optional:
            raise ValueError(f"Web boot resource was not exported: {source}")
    missing = entries - files.keys()
    if missing:
        raise ValueError(f"Web boot entries were not exported: {sorted(missing)}")
    return entries


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("command", choices=["fonts", "list"])
    parser.add_argument("--write", action="store_true")
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    if args.command == "list":
        boot = boot_set()
        print("\n".join(sorted(boot.scripts | boot.resources)))
        return
    if args.write:
        write_fonts()
    missing = missing_glyphs()
    if missing:
        for name, characters in missing.items():
            print(f"{name} lacks: {''.join(characters)}", file=sys.stderr)
        raise SystemExit("Boot fonts are stale. Run: python tools/ci/web_boot.py fonts --write")
    print("Boot fonts cover the title's text.")


if __name__ == "__main__":
    main()
