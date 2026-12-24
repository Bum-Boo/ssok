#!/usr/bin/env python3
"""Start the Godot 4.7 Web export from the title's files and download the rest behind it.

index.pck keeps what tools/ci/web_boot.py selects. Everything else moves to a content
pack and the workshop geometry to a third one; the page fetches both once the engine has
arrived and scenes/app.gd mounts them.
"""

from dataclasses import dataclass
import hashlib
import json
from pathlib import Path
import re
import struct
import sys

if __package__ in (None, ""):
    sys.path.insert(0, str(Path(__file__).resolve().parents[2]))
from tools.ci.web_boot import (GEOMETRY, ICU, LOCALES, PROJECT, WARM_GEOMETRY, WARM_LIST, boot_entries, boot_set,
                               boot_translation, trim_icu, warm_order)
from tools.ci.web_shader_warmup import MANIFEST, manifest_name


HEADER_SIZE = 112
ENTRY = struct.Struct("<QQ16sI")
LOADER_ANCHOR = "const engine = new Engine(GODOT_CONFIG);"
# The engine's feature test opens a second WebGL context only to see whether one can exist.
FEATURES_ANCHOR = "const missing = Engine.getMissingFeatures({"
FEATURES = ("const missing = window.__ssokWebGL2 && 'fetch' in window && window.isSecureContext && !GODOT_THREADS_ENABLED"
            " ? [] : Engine.getMissingFeatures({")
ENGINE_ANCHOR = '<script src="index.js"></script>'
PROGRESS_ANCHOR = "'onProgress': function (current, total) {"
PROGRESS = PROGRESS_ANCHOR + """
				if (window.__ssokEngine) {
					// The engine counts its pack here; the worker counts the engine itself.
					window.__ssokEngine.page = current;
					current += window.__ssokEngine.loaded;
				}"""
# A page that is busy stops reading its downloads, and this page is busy from the start:
# the loader script, WebGL and audio. A worker downloads and compiles the engine meanwhile
# and hands the module over; the engine's own request for the file gets an empty answer.
# If the worker cannot deliver, the engine loads the ordinary way.
ENGINE_LOAD = """<script>
window.__ssokEngine = (() => {
	if (!window.Worker || !window.ReadableStream || !WebAssembly.compileStreaming) {
		return null;
	}
	const state = {loaded: 0, page: 0, timing: null};
	const source = `self.onmessage = async (event) => {
		try {
			const response = await fetch(event.data);
			if (!response.ok) {
				throw new Error('Failed loading file: ' + response.status);
			}
			const reader = response.body.getReader();
			let loaded = 0;
			let reported = 0;
			const counted = new Response(new ReadableStream({
				async pull(controller) {
					const chunk = await reader.read();
					if (chunk.done) {
						controller.close();
						return;
					}
					loaded += chunk.value.byteLength;
					controller.enqueue(chunk.value);
					if (loaded - reported >= 524288) {
						reported = loaded;
						self.postMessage({loaded});
					}
				},
			}), {headers: {'content-type': 'application/wasm'}});
			const module = await WebAssembly.compileStreaming(counted);
			const entry = performance.getEntriesByType('resource')[0];
			self.postMessage({loaded, module, timing: entry && {
				origin: performance.timeOrigin, start: entry.startTime, end: entry.responseEnd,
				encoded: entry.encodedBodySize, decoded: entry.decodedBodySize, transferred: entry.transferSize,
			}});
		} catch (error) {
			self.postMessage({error: String(error)});
		}
	};`;
	let worker;
	try {
		worker = new Worker(URL.createObjectURL(new Blob([source], {type: 'text/javascript'})));
	} catch (_) {
		return null;
	}
	const compiled = new Promise((resolve, reject) => {
		worker.onerror = () => reject(new Error('Engine worker failed'));
		worker.onmessage = (event) => {
			if (event.data.error) {
				reject(new Error(event.data.error));
				return;
			}
			state.loaded = event.data.loaded;
			const bar = document.getElementById('status-progress');
			if (bar && bar.max > 1) {
				bar.value = state.page + state.loaded;
			}
			if (event.data.module) {
				state.timing = event.data.timing;
				resolve(event.data.module);
				worker.terminate();
			}
		};
	});
	// Settles when the engine's download is over, whichever way it ended.
	state.arrived = compiled.catch(() => {
		state.loaded = 0;
	});
	worker.postMessage(new URL('__WASM__', location.href).href);
	const nativeFetch = window.fetch;
	const streaming = WebAssembly.instantiateStreaming;
	window.fetch = function (input, init) {
		if (typeof input !== 'string' || !input.endsWith('__WASM__')) {
			return nativeFetch.call(this, input, init);
		}
		window.fetch = nativeFetch;
		return Promise.resolve(new Response(new Blob([]), {status: 200, headers: {'content-type': 'application/wasm'}}));
	};
	WebAssembly.instantiateStreaming = (response, imports) => {
		WebAssembly.instantiateStreaming = streaming;
		return compiled.then(
			(module) => WebAssembly.instantiate(module, imports).then((instance) => ({module, instance})),
			() => streaming(nativeFetch.call(window, '__WASM__'), imports),
		).catch((error) => {
			// The engine's loader only reports a failed download of its own.
			const notice = document.getElementById('status-notice');
			const bar = document.getElementById('status-progress');
			if (notice && bar) {
				notice.textContent = error instanceof Error ? error.message : String(error);
				notice.style.display = 'block';
				bar.style.display = 'none';
			}
			throw error;
		});
	};
	return state;
})();
	</script>"""
# Opening the audio device and the WebGL context takes tens of milliseconds each. The page
# does it while the engine downloads, and the engine then receives these same objects. The
# context attributes are the ones platform/web/display_server_web.cpp requests.
WARM_UP = """<script>
(() => {
	try {
		const gl = document.getElementById('canvas').getContext('webgl2', {
			alpha: __ALPHA__, depth: true, stencil: false, antialias: false, premultipliedAlpha: true,
			preserveDrawingBuffer: false, powerPreference: 'default', failIfMajorPerformanceCaveat: false,
		});
		// Emscripten enables every extension when it adopts the context; the lookups are slow the first time.
		(gl.getSupportedExtensions() || []).forEach((extension) => {
			if (!extension.includes('lose_context') && !extension.includes('debug')) {
				gl.getExtension(extension);
			}
		});
		window.__ssokWebGL2 = true;
	} catch (_) {
		// The engine reports missing WebGL 2 itself.
	}
	const name = window.AudioContext ? 'AudioContext' : 'webkitAudioContext';
	const Native = window[name];
	if (!Native) {
		return;
	}
	let warm = null;
	try {
		warm = new Native({});
	} catch (_) {
		return;
	}
	const Reused = function (options) {
		if (warm && (!options || Object.keys(options).length === 0)) {
			const context = warm;
			warm = null;
			return context;
		}
		return new Native(options);
	};
	Reused.prototype = Native.prototype;
	window[name] = Reused;
})();
		</script>"""
BRIDGE = """
window.__ssokPacks = (() => {
	const packs = __PACKS__;
	const shaders = __SHADERS__;
	const downloads = {};
	const copied = {};
	function download(name) {
		if (!downloads[name]) {
			downloads[name] = (async () => {
				const timeout = new AbortController();
				const timer = setTimeout(() => timeout.abort(), 90000);
				try {
					const response = await fetch(packs[name].file, {signal: timeout.signal});
					if (!response.ok) {
						throw new Error(`Pack download: ${response.status}`);
					}
					const buffer = await response.arrayBuffer();
					if (buffer.byteLength !== packs[name].size) {
						throw new Error('Incomplete pack');
					}
					return buffer;
				} finally {
					clearTimeout(timer);
				}
			})();
			// A failed attempt is forgotten, so the next request downloads again.
			downloads[name].catch(() => {
				delete downloads[name];
			});
		}
		return downloads[name];
	}
	let warmed = false;
	// The programs the first missions link, built on the engine's own context and on the
	// browser's compile threads while the title is up (tools/ci/web_shader_warmup.py).
	async function warm() {
		if (warmed || !shaders || window.__ssokShaderCapture) {
			return;
		}
		warmed = true;
		try {
			const gl = document.getElementById('canvas').getContext('webgl2');
			// Without parallel compilation the build would hold up the title's frames.
			const parallel = gl && gl.getExtension('KHR_parallel_shader_compile');
			if (!parallel) {
				return;
			}
			const response = await fetch(shaders);
			if (!response.ok || gl.isContextLost()) {
				return;
			}
			const manifest = await response.json();
			const lines = manifest.lines;
			const sources = manifest.shaders.map((runs) => runs.flatMap((run) =>
				typeof run === 'number' ? [lines[run]] : lines.slice(run[0], run[0] + run[1])).join('\\n'));
			const built = manifest.programs.map((entry) => {
				const program = gl.createProgram();
				const stages = entry.s.map(([kind, index]) => {
					const shader = gl.createShader(kind);
					gl.shaderSource(shader, sources[index]);
					gl.compileShader(shader);
					gl.attachShader(program, shader);
					return shader;
				});
				for (const [location, name] of entry.a) {
					gl.bindAttribLocation(program, location, name);
				}
				if (entry.tf) {
					gl.transformFeedbackVaryings(program, entry.tf[0], entry.tf[1]);
				}
				gl.linkProgram(program);
				return [program, stages];
			});
			// The cache keeps the result; the objects go once the threads are done with them.
			const release = () => {
				if (gl.isContextLost()) {
					return;
				}
				if (!built.every(([program]) => gl.getProgramParameter(program, parallel.COMPLETION_STATUS_KHR))) {
					setTimeout(release, 250);
					return;
				}
				for (const [program, stages] of built) {
					stages.forEach((shader) => gl.deleteShader(shader));
					gl.deleteProgram(program);
				}
			};
			setTimeout(release, 250);
		} catch (_) {
			// Only a speed-up: the engine builds what it needs itself.
		}
	}
	let started = false;
	// One after the other, in the order the game mounts them.
	function start() {
		if (started) {
			return;
		}
		started = true;
		Object.keys(packs).reduce((previous, name) => previous.then(() => download(name)).catch(() => {}), Promise.resolve());
	}
	// The engine's own download has the connection to itself until it completes.
	if (window.__ssokEngine) {
		window.__ssokEngine.arrived.then(start);
	} else {
		try {
			new PerformanceObserver((list, observer) => {
				if (list.getEntries().some((entry) => new URL(entry.name).pathname.endsWith('/index.wasm'))) {
					observer.disconnect();
					start();
				}
			}).observe({type: 'resource', buffered: true});
		} catch (_) {
			// The game asks for the packs once it runs.
		}
	}
	return {
		// The engine keeps the file in its in-memory filesystem; the app mounts it from there.
		async prepare(name, path, done) {
			try {
				if (!copied[name]) {
					engine.copyToFS(path, await download(name));
					copied[name] = true;
					// Stay settled, so nothing downloads it again, without keeping the bytes.
					downloads[name] = Promise.resolve();
				}
			} catch (_) {
				// The app displays its localized recovery screen.
			}
			done(Boolean(copied[name]));
			start();
		},
		warm,
	};
})();
"""


@dataclass(frozen=True)
class Pack:
    header: bytes
    files: dict[str, bytes]

    @classmethod
    def parse(cls, data: bytes):
        # PCK v4, relative offsets, no directory or entry encryption. Refuse a new
        # format instead of silently emitting a pack the pinned engine cannot read.
        header = data[:HEADER_SIZE]
        if len(header) != HEADER_SIZE or struct.unpack_from("<4s5I", header) != (b"GDPC", 4, 4, 7, 2, 2):
            raise ValueError("Expected a plain Godot 4.7.2 PCK v4")
        base, directory = struct.unpack_from("<QQ", header, 24)
        if not HEADER_SIZE <= base <= directory <= len(data) - 4:
            raise ValueError("Invalid PCK directory")
        count, = struct.unpack_from("<I", data, directory)
        cursor = directory + 4
        files = {}
        for _ in range(count):
            name_len, = struct.unpack_from("<I", data, cursor)
            cursor += 4
            name = data[cursor:cursor + name_len].rstrip(b"\0").decode("utf-8")
            cursor += name_len
            offset, size, checksum, flags = ENTRY.unpack_from(data, cursor)
            cursor += ENTRY.size
            contents = data[base + offset:base + offset + size]
            if (not name or name in files or name_len % 4 or flags or offset % 16
                    or base + offset + size > directory or hashlib.md5(contents).digest() != checksum):
                raise ValueError(f"Invalid or unsupported PCK entry: {name}")
            files[name] = contents
        if cursor != len(data):
            raise ValueError("Unexpected PCK directory trailer")
        return cls(header, files)

    def encode(self):
        result = bytearray(self.header)
        directory = bytearray(struct.pack("<I", len(self.files)))
        for name, contents in self.files.items():
            path = name.encode("utf-8")
            path += b"\0" * (-len(path) % 4)
            directory.extend(struct.pack("<I", len(path)))
            directory.extend(path)
            directory.extend(ENTRY.pack(len(result) - HEADER_SIZE, len(contents), hashlib.md5(contents).digest(), 0))
            result.extend(contents)
            result.extend(b"\0" * (-len(result) % 16))
        struct.pack_into("<QQ", result, 24, HEADER_SIZE, len(result))
        result.extend(directory)
        return bytes(result)


def workshop_only(name: str) -> bool:
    return name.startswith(GEOMETRY) or (name.startswith(".godot/imported/") and name.endswith(".mesh"))


def add_loader(html: str, boot_size: int, packs: dict[str, tuple[str, int]], transparent: bool = False,
               shaders: str | None = None) -> str:
    config = re.search(r"^const GODOT_CONFIG = (\{.+\});$", html, re.MULTILINE)
    if (config is None or html.count(LOADER_ANCHOR) != 1 or html.count("<head>") != 1 or html.count(ENGINE_ANCHOR) != 1
            or html.count(FEATURES_ANCHOR) != 1 or html.count(PROGRESS_ANCHOR) != 1):
        raise ValueError("Unrecognized Godot Web loader")
    settings = json.loads(config[1])
    settings["fileSizes"]["index.pck"] = boot_size
    html = html[:config.start(1)] + json.dumps(settings, separators=(",", ":")) + html[config.end(1):]
    html = html.replace("<head>", "<head>\n\t" + ENGINE_LOAD.replace("__WASM__", "index.wasm") + "\n"
        '\t<link rel="preload" as="fetch" href="index.pck" crossorigin="anonymous">', 1)
    # After the loader script: the worker starts while the page waits for that script.
    html = html.replace(ENGINE_ANCHOR, ENGINE_ANCHOR + "\n\t\t"
                        + WARM_UP.replace("__ALPHA__", "true" if transparent else "false"), 1)
    html = html.replace(FEATURES_ANCHOR, FEATURES, 1)
    html = html.replace(PROGRESS_ANCHOR, PROGRESS, 1)
    table = {key: {"file": name, "size": size} for key, (name, size) in packs.items()}
    bridge = BRIDGE.replace("__PACKS__", json.dumps(table)).replace("__SHADERS__", json.dumps(shaders))
    return html.replace(LOADER_ANCHOR, LOADER_ANCHOR + bridge, 1)


def split_web_pack(folder: Path, project: Path = PROJECT, manifest: Path = MANIFEST) -> list[Path]:
    """Rewrites index.pck and index.html; returns the deferred packs in mount order."""
    primary_path = folder / "index.pck"
    html_path = folder / "index.html"
    original = Pack.parse(primary_path.read_bytes())
    wanted = boot_entries(original.files, project)
    boot, content, workshop = {}, {}, {}
    for name, contents in original.files.items():
        (workshop if workshop_only(name) else boot if name in wanted else content)[name] = contents
    if wanted - boot.keys() or "project.binary" not in boot or not content or not workshop:
        raise ValueError("Web export has no title files, content or workshop geometry")
    # The title reads these in a reduced form. The content pack restores the catalogs;
    # ICU loads once, so the Web export goes without the word dictionaries (web_boot.trim_icu).
    reduced = {ICU: trim_icu(boot[ICU])}
    strings = boot_set(project).strings
    for name in [name for name in boot if name.startswith(LOCALES) and name.endswith(".po")]:
        content[name] = boot[name]
        reduced[name] = boot_translation(boot[name].decode("utf-8"), strings).encode("utf-8")
    boot.update(reduced)
    # The app compiles these on the title, a few at a time, before a route asks for them.
    content[WARM_LIST] = "\n".join(name if name == WARM_GEOMETRY else f"res://{name}"
                                   for name in warm_order(project)).encode("utf-8")
    encoded = {key: Pack(original.header, files).encode() for key, files in
               (("boot", boot), ("content", content), ("workshop", workshop))}
    readback = {key: Pack.parse(data).files for key, data in encoded.items()}
    restored = readback["boot"] | readback["content"] | readback["workshop"]
    if (readback["boot"] != boot or readback["workshop"].keys() & (boot.keys() | content.keys())
            or readback["content"].keys() & boot.keys() != reduced.keys() - {ICU}
            or {name: data for name, data in restored.items() if name not in (ICU, WARM_LIST)}
            != {name: data for name, data in original.files.items() if name != ICU}):
        raise ValueError("Web pack split lost or changed exported files")
    paths = {}
    for key in ("content", "workshop"):
        paths[key] = folder / f"{key}-{hashlib.sha256(encoded[key]).hexdigest()[:16]}.pck"
        paths[key].write_bytes(encoded[key])
    shaders = None
    if manifest.is_file():
        data = manifest.read_bytes()
        shaders = manifest_name(data)
        (folder / shaders).write_bytes(data)
    settings = (project / "project.godot").read_text(encoding="utf-8")
    transparent = re.search(r"^window/per_pixel_transparency/allowed=true$", settings, re.MULTILINE) is not None
    html = add_loader(html_path.read_text(encoding="utf-8"), len(encoded["boot"]),
                      {key: (path.name, len(encoded[key])) for key, path in paths.items()}, transparent, shaders)
    primary_path.write_bytes(encoded["boot"])
    html_path.write_text(html, encoding="utf-8", newline="\n")
    return list(paths.values())


if __name__ == "__main__":
    print(*split_web_pack(Path(sys.argv[1])), sep="\n")
