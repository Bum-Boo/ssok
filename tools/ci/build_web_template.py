#!/usr/bin/env python3
"""Build ssok's size-optimized, non-threaded Godot 4.7.2 Web template.

The engine leaves out the modules, subsystems and classes ssok does not use
(web_build_profile.py checks that list against the project).
"""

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
BUILD_NAME = "ssok_web_lean_ed1daf0bf"
EMSDK = "e4fe26ef59168ff44f4c23c466e497bf60b3411e"
EMSCRIPTEN = "4.0.20"
ARCHIVES = {
    "godotengine/godot": (GODOT, "e607e9985e1c201bc9cdc1aec8a120f0c3f53b9603f1f828e2b748534a2471ef"),
    "emscripten-core/emsdk": (EMSDK, "08f964cf3f44e2f261ccfe6c3a4865fb48ccd744de6dafa237cad501b586c937"),
}
PROFILE = Path(__file__).resolve().with_name("web_template.build")
# Textures are imported lossless (WebP) and fonts are OpenType without MSDF, so the VRAM
# codecs, JPEG and MSDF go. Runtime SVG, RegEx, WebP and Crypto (mbedtls) are used and stay,
# and so does Brotli: the engine's own fallback font is a WOFF2 file.
DISABLED_MODULES = (
    "jolt_physics", "csg", "gridmap", "navigation_2d", "navigation_3d", "gltf", "fbx", "noise",
    "enet", "multiplayer", "webrtc", "websocket", "theora", "ogg", "vorbis", "mp3",
    "interactive_music", "upnp", "bmp", "dds", "hdr", "tga", "tinyexr", "ktx",
    "astcenc", "basis_universal", "bcdec", "camera", "etcpak", "godot_physics_2d", "jpg", "jsonrpc",
    "meshoptimizer", "msdfgen", "text_server_fb", "vhacd", "visual_shader", "zip",
)
# Edits to the pinned source, matched by exact text: a changed upstream file stops the build
# instead of producing a different engine.
PATCHES = {
    "lazy-gles3-shader-variants": (
        "drivers/gles3/shader_gles3.cpp",
        """	for (int i = 0; i < variant_count; i++) {
		p_version->variants.push_back(AHashMap<uint64_t, Version::Specialization>());
		Version::Specialization spec;
		_compile_specialization(spec, i, p_version, specialization_default_mask);
		p_version->variants[i].insert(specialization_default_mask, spec);
	}
""",
        """	for (int i = 0; i < variant_count; i++) {
		// ssok: _version_bind_shader() compiles a variant when it is first bound. Compiling
		// all of them here makes the Web start-up build dozens of programs it never draws with.
		p_version->variants.push_back(AHashMap<uint64_t, Version::Specialization>());
	}
"""),
    "lazy-gles3-default-scene-shader": (
        "drivers/gles3/rasterizer_scene_gles3.cpp",
        """		scene_globals.shader_default_version = material_storage->shaders.scene_shader.version_create();
		material_storage->shaders.scene_shader.version_bind_shader(scene_globals.shader_default_version, SceneShaderGLES3::MODE_COLOR);
""",
        """		scene_globals.shader_default_version = material_storage->shaders.scene_shader.version_create();
		// ssok: nothing draws with this version. Binding it here built the full 3D scene
		// program at start-up, about 0.8 s on a Direct3D 11 GPU before the 2D title could draw.
"""),
}
FLAGS = ("platform=web", "target=template_release", "threads=no", "production=yes",
         "optimize=size_extra", "disable_xr=yes", "disable_physics_2d=yes", "disable_navigation_2d=yes",
         "disable_navigation_3d=yes", "builtin_certs=no", "minizip=no", "graphite=no",
         *(f"module_{name}_enabled=no" for name in DISABLED_MODULES))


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


def patch(godot: Path) -> None:
    for name, (file, original, replacement) in PATCHES.items():
        path = godot / file
        text = path.read_text(encoding="utf-8")
        if replacement in text:
            continue
        if text.count(original) != 1:
            raise ValueError(f"Patch {name} does not match {file}")
        path.write_text(text.replace(original, replacement), encoding="utf-8", newline="\n")


def build(directory: Path, output: Path, jobs: int) -> None:
    directory.mkdir(parents=True, exist_ok=True)
    (directory / ".gdignore").touch()
    godot = source("godotengine/godot", directory)
    patch(godot)
    sdk = source("emscripten-core/emsdk", directory)
    emsdk = [sys.executable, str(sdk / "emsdk.py")]
    subprocess.run([*emsdk, "install", EMSCRIPTEN], cwd=sdk, check=True)
    subprocess.run([*emsdk, "activate", EMSCRIPTEN], cwd=sdk, check=True)
    environment = dict(os.environ, BUILD_NAME=BUILD_NAME, EMSDK=str(sdk), EM_CONFIG=str(sdk / ".emscripten"),
                       PATH=os.pathsep.join((str(sdk / "upstream" / "emscripten"), os.environ["PATH"])))
    subprocess.run([sys.executable, "-m", "SCons", "-j", str(jobs), *FLAGS, f"build_profile={PROFILE.as_posix()}"],
                   cwd=godot, env=environment, check=True)
    template = godot / "bin/godot.web.template_release.wasm32.nothreads.zip"
    output.parent.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(template, output)
    receipt = {"godot_source": GODOT, "build_name": BUILD_NAME, "emsdk_source": EMSDK, "emscripten": EMSCRIPTEN,
               "scons_flags": FLAGS, "source_patches": sorted(PATCHES), "build_profile_sha256": digest(PROFILE), "template_sha256": digest(output)}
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
