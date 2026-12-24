#!/usr/bin/env python3
"""The WebGL programs the Web build links after the title, captured for the page to prebuild.

On a hardware GPU, Chrome translates and compiles each program when the engine links it, and
the first mission links about twenty at once (more than a second on Direct3D 11). The page
builds the same programs on the browser's compile threads while the title is up
(KHR_parallel_shader_compile), so the engine finds them in the GPU process's program cache.

The engine generates identical sources on SwiftShader and on hardware GPUs, so a headless
capture is valid everywhere. It must match the build it ships with:

    python tools/ci/web_shader_warmup.py --directory build/web --write   # after a shader change
    python tools/ci/web_shader_warmup.py --directory build/web --check   # CI
"""

import argparse
import hashlib
import json
from pathlib import Path
import sys

if __package__ in (None, ""):
    sys.path.insert(0, str(Path(__file__).resolve().parents[2]))

from tools.ci.web_boot import PROJECT

MANIFEST = Path(__file__).resolve().with_name("web_shaders.json")
# The first mission of each world: together they link every program the stages use today.
MISSIONS = ("1-1", "2-1", "3-1")

CAPTURE = r"""
(() => {
	const P = WebGL2RenderingContext.prototype;
	const sources = new WeakMap(), parts = new WeakMap();
	const linked = window.__ssokPrograms = [];
	// The page's own prebuild would otherwise be captured as the engine's.
	window.__ssokShaderCapture = true;
	const original = {};
	for (const name of ['shaderSource', 'attachShader', 'bindAttribLocation', 'transformFeedbackVaryings', 'linkProgram']) {
		original[name] = P[name];
	}
	const entry = (program) => {
		if (!parts.has(program)) parts.set(program, {shaders: [], attribs: [], tf: null});
		return parts.get(program);
	};
	P.shaderSource = function (shader, source) {
		sources.set(shader, source);
		return original.shaderSource.call(this, shader, source);
	};
	P.attachShader = function (program, shader) {
		entry(program).shaders.push(shader);
		return original.attachShader.call(this, program, shader);
	};
	P.bindAttribLocation = function (program, index, name) {
		entry(program).attribs.push([index, name]);
		return original.bindAttribLocation.call(this, program, index, name);
	};
	P.transformFeedbackVaryings = function (program, varyings, mode) {
		entry(program).tf = [Array.from(varyings), mode];
		return original.transformFeedbackVaryings.call(this, program, varyings, mode);
	};
	P.linkProgram = function (program) {
		const found = parts.get(program);
		if (found && window.__ssokCapturing) {
			linked.push({
				shaders: found.shaders.map((shader) => [this.getShaderParameter(shader, this.SHADER_TYPE), sources.get(shader)]),
				attribs: found.attribs.slice(), tf: found.tf,
			});
		}
		return original.linkProgram.call(this, program);
	};
})();
"""
TITLE = """() => window.__ssokRoute?.screen === 'title' && window.__ssokRoute.points.play?.length === 2"""
STAGES = """(world) => window.__ssokRoute?.screen === 'stages' && window.__ssokRoute.points[world]?.length === 2"""
POINT = """(id) => { const p = window.__ssokRoute?.points?.[id]; return p?.length === 2 && p; }"""
READY = """(id) => { const m = window.__ssokCampaign, r = window.__ssokRoute;
	return r?.screen === 'stage' && m?.id === id && m.controls.exit.length === 2; }"""


def key(program: dict) -> str:
    return json.dumps([program["shaders"], program["attribs"], program["tf"]], separators=(",", ":"))


def encode(programs: list[dict]) -> dict:
    """Shares lines between sources: the variants of one shader differ in a few #defines."""
    lines: dict[str, int] = {}
    shaders: dict[str, int] = {}
    encoded_shaders: list[list] = []
    encoded_programs = []
    unique = {}
    for program in programs:
        unique.setdefault(key(program), program)
    for program in unique.values():
        stages = []
        for kind, source in program["shaders"]:
            if source not in shaders:
                shaders[source] = len(encoded_shaders)
                indices = [lines.setdefault(line, len(lines)) for line in source.split("\n")]
                runs, start = [], 0
                while start < len(indices):
                    end = start
                    while end + 1 < len(indices) and indices[end + 1] == indices[end] + 1:
                        end += 1
                    runs.append(indices[start] if end == start else [indices[start], end - start + 1])
                    start = end + 1
                encoded_shaders.append(runs)
            stages.append([kind, shaders[source]])
        encoded_programs.append({"s": stages, "a": program["attribs"], "tf": program["tf"]})
    return {"lines": list(lines), "shaders": encoded_shaders, "programs": encoded_programs}


def decode(manifest: dict) -> list[dict]:
    lines = manifest["lines"]
    sources = ["\n".join(line for run in runs for line in (
        [lines[run]] if isinstance(run, int) else lines[run[0]:run[0] + run[1]])) for runs in manifest["shaders"]]
    return [{"shaders": [[kind, sources[index]] for kind, index in program["s"]], "attribs": program["a"],
             "tf": program["tf"]} for program in manifest["programs"]]


def capture(directory: Path, missions: tuple[str, ...] = MISSIONS) -> list[dict]:
    from playwright.sync_api import sync_playwright
    from tools.ci.browser_web_load import SWIFTSHADER, pages_server

    with pages_server(directory) as url, sync_playwright() as playwright:
        browser = playwright.chromium.launch(headless=True, args=SWIFTSHADER)
        try:
            page = browser.new_context(locale="en-US", viewport={"width": 1400, "height": 950},
                                       service_workers="block").new_page()
            errors = []
            page.on("pageerror", lambda error: errors.append(str(error)))
            page.add_init_script(CAPTURE)
            page.goto(url + "?ssok_verify=1&ssok_workshop=0", wait_until="commit", timeout=90000)
            page.wait_for_function(TITLE, timeout=120000)
            # Everything the title needs is linked before it shows.
            page.evaluate("() => { window.__ssokCapturing = true; }")
            page.mouse.click(*page.evaluate("() => window.__ssokRoute.points.play"))
            for mission in missions:
                world = f"world_{int(mission.split('-')[0]) - 1}"
                page.wait_for_function(STAGES, arg=world, timeout=120000)
                page.mouse.click(*page.evaluate("(w) => window.__ssokRoute.points[w]", world))
                page.mouse.click(*page.wait_for_function(POINT, arg=mission, timeout=45000).json_value())
                page.wait_for_function(READY, arg=mission, timeout=120000)
                page.wait_for_timeout(1000)
                page.mouse.click(*page.evaluate("() => window.__ssokCampaign.controls.exit"))
            page.wait_for_function(STAGES, arg="world_0", timeout=120000)
            if errors:
                raise RuntimeError(f"Page errors during the capture: {errors[:3]}")
            return page.evaluate("() => window.__ssokPrograms")
        finally:
            browser.close()


def manifest_name(data: bytes) -> str:
    return f"shaders-{hashlib.sha256(data).hexdigest()[:16]}.json"


def serialized(manifest: dict) -> bytes:
    return (json.dumps(manifest, separators=(",", ":"), ensure_ascii=False) + "\n").encode("utf-8")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--directory", type=Path, default=PROJECT / "build/web")
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument("--write", action="store_true")
    mode.add_argument("--check", action="store_true")
    args = parser.parse_args()
    programs = capture(args.directory.resolve())
    if not programs:
        raise SystemExit("The capture linked no programs after the title")
    manifest = encode(programs)
    if args.write:
        MANIFEST.write_bytes(serialized(manifest))
        print(f"{MANIFEST.name}: {len(manifest['programs'])} programs, {len(serialized(manifest))} bytes")
        return
    shipped = {key(program) for program in decode(json.loads(MANIFEST.read_text(encoding="utf-8")))} \
        if MANIFEST.exists() else set()
    linked = {key(program) for program in programs}
    if linked != shipped:
        raise SystemExit(f"{MANIFEST.name} is stale: {len(linked - shipped)} linked programs are missing, "
                         f"{len(shipped - linked)} are no longer linked. After a Web build, run: "
                         "python tools/ci/web_shader_warmup.py --directory build/web --write")
    print(f"{MANIFEST.name} matches the {len(linked)} programs linked after the title.")


if __name__ == "__main__":
    main()
