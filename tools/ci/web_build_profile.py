#!/usr/bin/env python3
"""Engine classes the Web template leaves out, because ssok never reaches them.

tools/ci/web_template.build is a Godot build profile: build_web_template.py compiles the
template without registering the listed classes, which makes it smaller and quicker to
start. A script or scene that names one of them would fail in the Web export only, so:

    python tools/ci/web_build_profile.py --check                  # in the test suite
    python tools/ci/web_build_profile.py --write --godot <editor>  # then rebuild the template
"""

from __future__ import annotations

import argparse
import json
from pathlib import Path
import re
import subprocess
import sys
import tempfile

PROJECT = Path(__file__).resolve().parents[2]
PROFILE = PROJECT / "tools/ci/web_template.build"
SKIPPED = ("build/", "tests/", "tools/", "docs/", ".godot/")
# The engine hands out instances of these as their base type (theme items, input events,
# default materials), and scripts may duplicate or inspect them without naming the class.
HANDED_OUT = ("StyleBox", "Font", "Texture2D", "InputEvent", "Shape3D", "Material", "Mesh", "Theme",
              "Environment", "PhysicsMaterial", "World3D", "World2D", "Tweener", "Sky", "CameraAttributes")
# ...except these, which only exist once a project asks for the feature by name.
NEVER_IMPLICIT = ("ParticleProcessMaterial", "FogMaterial", "TextMesh", "RibbonTrailMesh", "TubeTrailMesh",
                  "NoiseTexture2D", "CameraTexture", "Texture2DRD", "ExternalTexture")
# Bindings whose C++ class has another name; a profile entry would not compile.
NOT_PLAIN = ("Mutex", "Semaphore", "Thread", "Logger")
# GDExtension back ends: large method tables that only an extension could instantiate.
EXTENSIONS = ("PhysicsServer2DExtension", "PhysicsServer3DExtension", "PhysicsDirectBodyState2DExtension",
              "PhysicsDirectBodyState3DExtension", "PhysicsDirectSpaceState2DExtension",
              "PhysicsDirectSpaceState3DExtension", "ScriptLanguageExtension", "RenderDataExtension",
              "RenderSceneDataExtension")
_TOKEN = re.compile(r'#[^\n]*|"""(?:\\.|[^\\])*?"""|"(?:\\.|[^"\\\n])*"|\'(?:\\.|[^\'\\\n])*\'|[A-Za-z_][A-Za-z0-9_]*')
_WORD = re.compile(r"[A-Za-z_][A-Za-z0-9_]*")


def named_words(project: Path = PROJECT) -> dict[str, str]:
    """Every identifier-like word in scripts, scenes and resources, with one file that has it.

    Strings count: ClassDB.instantiate("X"), is_class("X") and theme types name classes too.
    """
    words: dict[str, str] = {}
    for path in sorted(project.rglob("*")):
        name = path.relative_to(project).as_posix()
        if name.startswith(SKIPPED) or not path.is_file():
            continue
        if path.suffix == ".gd":
            for token in _TOKEN.findall(path.read_text(encoding="utf-8")):
                if token[0] != "#":
                    for word in _WORD.findall(token):
                        words.setdefault(word, name)
        elif path.suffix in (".tscn", ".tres", ".import") or path.name == "project.godot":
            for word in _WORD.findall(path.read_text(encoding="utf-8", errors="replace")):
                words.setdefault(word, name)
    return words


def check(project: Path = PROJECT, profile: Path = PROFILE) -> dict[str, str]:
    """Disabled classes that the project names, with a file that names each."""
    disabled = set(json.loads(profile.read_text(encoding="utf-8"))["disabled_classes"])
    words = named_words(project)
    return {name: words[name] for name in sorted(disabled & words.keys())}


def _referenced(types: str | None, classes: dict) -> set[str]:
    return {part.strip() for part in re.split(r"[,;\[\]]|::", types or "")} & classes.keys()


def disabled_classes(api: dict, project: Path = PROJECT) -> list[str]:
    classes = {entry["name"]: entry for entry in api["classes"] if entry.get("api_type") == "core"}

    def ancestors(name: str) -> list[str]:
        chain = []
        while classes.get(name, {}).get("inherits"):
            name = classes[name]["inherits"]
            chain.append(name)
        return chain

    # GDScript resolves the type of every call it compiles, so keep what a kept class can return.
    references = {}
    for name, entry in classes.items():
        found = set(ancestors(name)[:1])
        for method in entry.get("methods", []):
            found |= _referenced(method.get("return_value", {}).get("type"), classes)
            for argument in method.get("arguments", []):
                found |= _referenced(argument.get("type"), classes)
        for member in entry.get("properties", []):
            found |= _referenced(member.get("type"), classes)
        for signal in entry.get("signals", []):
            for argument in signal.get("arguments", []):
                found |= _referenced(argument.get("type"), classes)
        references[name] = found
    pending = [name for name in named_words(project) if name in classes]
    pending += [name for name in classes if set(ancestors(name)) & set(HANDED_OUT) and name not in NEVER_IMPLICIT]
    kept = set()
    while pending:
        name = pending.pop()
        if name not in kept:
            kept.add(name)
            pending += references[name]
    disabled = {name for name in classes.keys() - kept
                if name not in NOT_PLAIN and {"Node", "RefCounted"} & set(ancestors(name))}
    return sorted(disabled | (set(EXTENSIONS) & classes.keys() - kept))


def write(godot: str, project: Path = PROJECT, profile: Path = PROFILE) -> None:
    with tempfile.TemporaryDirectory(prefix="ssok-engine-api-") as temporary:
        subprocess.run([godot, "--headless", "--dump-extension-api"], cwd=temporary, check=True,
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        api = json.loads((Path(temporary) / "extension_api.json").read_text(encoding="utf-8"))
    names = disabled_classes(api, project)
    profile.write_text(json.dumps({"type": "build_profile", "disabled_classes": names}, indent="\t") + "\n",
                       encoding="utf-8", newline="\n")
    print(f"{profile.relative_to(project).as_posix()}: {len(names)} classes left out")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--write", action="store_true")
    parser.add_argument("--check", action="store_true")
    parser.add_argument("--godot", default="godot")
    args = parser.parse_args()
    if args.write:
        write(args.godot)
    conflicts = check()
    if conflicts:
        for name, path in conflicts.items():
            print(f"{name} is named in {path} but left out of the Web template", file=sys.stderr)
        raise SystemExit("Run: python tools/ci/web_build_profile.py --write --godot <editor>, "
                         "then rebuild the template (tools/ci/build_web_template.py)")
    print("The Web template keeps every engine class the project names.")


if __name__ == "__main__":
    main()
