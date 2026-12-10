#!/usr/bin/env python3
"""Build ssok's size-optimized, non-threaded Godot 4.7.2 Web template."""

import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tarfile
import urllib.request

GODOT = "ed1daf0bf001b61586d9930840f2f1394092c079"
# Changes to the physics build must get a new name and pass the walking gate.
BUILD_NAME = "ssok_web_size_ed1daf0bf"
EMSDK = "e4fe26ef59168ff44f4c23c466e497bf60b3411e"
EMSCRIPTEN = "4.0.20"
ARCHIVES = {
    "godotengine/godot": (GODOT, "e607e9985e1c201bc9cdc1aec8a120f0c3f53b9603f1f828e2b748534a2471ef"),
    "emscripten-core/emsdk": (EMSDK, "08f964cf3f44e2f261ccfe6c3a4865fb48ccd744de6dafa237cad501b586c937"),
}
DISABLED_MODULES = (
    "jolt_physics", "csg", "gridmap", "navigation_2d", "navigation_3d", "gltf", "fbx", "noise",
    "enet", "multiplayer", "webrtc", "websocket", "theora", "ogg", "vorbis", "mp3",
    "interactive_music", "upnp", "bmp", "dds", "hdr", "tga", "tinyexr", "ktx",
)
FLAGS = ("platform=web", "target=template_release", "threads=no", "production=yes",
         "optimize=size_extra", "disable_xr=yes", *(f"module_{name}_enabled=no" for name in DISABLED_MODULES))


def digest(file: Path) -> str:
    with file.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def source(repo: str, directory: Path) -> Path:
    revision, expected = ARCHIVES[repo]
    name = repo.split("/")[1]
    archive = directory / f"{name}-{revision}.tar.gz"
    if not archive.exists():
        partial = archive.with_suffix(".partial")
        with urllib.request.urlopen(f"https://codeload.github.com/{repo}/tar.gz/{revision}", timeout=120) as response:
            with partial.open("wb") as output:
                shutil.copyfileobj(response, output)
        partial.replace(archive)
    if digest(archive) != expected:
        raise ValueError(f"SHA-256 mismatch: {archive}")
    folder = directory / f"{name}-{revision}"
    marker = folder / ".ssok-source-sha256"
    if not marker.exists() or marker.read_text().strip() != expected:
        with tarfile.open(archive) as package:
            package.extractall(directory, filter="data")
        marker.write_text(expected + "\n", encoding="ascii")
    return folder


def build(directory: Path, output: Path, jobs: int) -> None:
    directory.mkdir(parents=True, exist_ok=True)
    (directory / ".gdignore").touch()
    godot = source("godotengine/godot", directory)
    sdk = source("emscripten-core/emsdk", directory)
    emsdk = [sys.executable, str(sdk / "emsdk.py")]
    subprocess.run([*emsdk, "install", EMSCRIPTEN], cwd=sdk, check=True)
    subprocess.run([*emsdk, "activate", EMSCRIPTEN], cwd=sdk, check=True)
    environment = dict(os.environ, BUILD_NAME=BUILD_NAME, EMSDK=str(sdk), EM_CONFIG=str(sdk / ".emscripten"),
                       PATH=os.pathsep.join((str(sdk / "upstream" / "emscripten"), os.environ["PATH"])))
    subprocess.run([sys.executable, "-m", "SCons", "-j", str(jobs), *FLAGS], cwd=godot, env=environment, check=True)
    template = godot / "bin/godot.web.template_release.wasm32.nothreads.zip"
    output.parent.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(template, output)
    receipt = {"godot_source": GODOT, "build_name": BUILD_NAME, "emsdk_source": EMSDK, "emscripten": EMSCRIPTEN,
               "scons_flags": FLAGS, "template_sha256": digest(output)}
    output.with_suffix(".json").write_text(json.dumps(receipt, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(receipt, indent=2))


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--directory", type=Path, default=Path("build/web-toolchain"))
    parser.add_argument("--output", type=Path, default=Path("build/web-toolchain/web_nothreads_release.zip"))
    parser.add_argument("--jobs", type=int, default=min(12, os.cpu_count() or 1))
    args = parser.parse_args()
    if args.jobs < 1:
        parser.error("--jobs must be positive")
    build(args.directory.resolve(), args.output.resolve(), args.jobs)


if __name__ == "__main__":
    main()
