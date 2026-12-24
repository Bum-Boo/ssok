"""Bundle the stage evaluator's source/model identity for exported applications."""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path

DIRECTORIES = (
    "src/core", "src/runtime", "src/profiles", "presets", "stages",
    "assets/parts", "assets/meshes", "assets/construction_kit/parts",
    "assets/construction_kit/meshes", "assets/power/parts", "assets/power/meshes",
)


def digest(path: Path) -> str:
    source = path.read_bytes()
    if path.suffix != ".res":
        source = source.replace(b"\r\n", b"\n")
    return hashlib.sha256(source).hexdigest()


def identity_text(project: Path) -> str:
    hashes = {
        "res://" + path.relative_to(project).as_posix(): digest(path)
        for directory in DIRECTORIES
        for path in sorted((project / directory).rglob("*"))
        if path.suffix in {".gd", ".tres", ".res", ".tscn"}
    }
    return json.dumps(hashes, sort_keys=True, indent=2) + "\n"


def write_identity(project: Path) -> Path:
    target = project / "assets/stage_runtime_identity.json"
    target.write_text(identity_text(project), encoding="utf-8", newline="\n")
    return target


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    project = Path(__file__).resolve().parents[2]
    if args.check:
        target = project / "assets/stage_runtime_identity.json"
        if not target.exists() or target.read_text(encoding="utf-8") != identity_text(project):
            raise SystemExit("Stage runtime identity is stale. Run tools/ci/stage_identity.py.")
    else:
        write_identity(project)
