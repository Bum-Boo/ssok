#!/usr/bin/env python3
"""Measure fresh-profile SSOK startup against Pages or a Pages-like static server."""

from __future__ import annotations

import argparse
from contextlib import contextmanager
import gzip
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
from pathlib import Path
from statistics import median
from threading import Thread
from urllib.parse import urlsplit

from playwright.sync_api import TimeoutError as PlaywrightTimeout, sync_playwright


SWIFTSHADER = ["--enable-unsafe-swiftshader", "--use-gl=angle", "--use-angle=swiftshader"]
TYPES = {
    ".html": "text/html; charset=utf-8",
    ".js": "application/javascript; charset=utf-8",
    ".pck": "application/octet-stream",
    ".wasm": "application/wasm",
    ".png": "image/png",
    ".json": "application/json; charset=utf-8",
}

# Observe the pinned Emscripten loader without delaying the returned promises or
# changing streaming compilation. Remove the RAF hook on the first engine tick.
INIT = """(() => {
    const marks = window.__ssokLoad = {};
    const overlay = new MutationObserver((records) => {
        if (records.some((r) => Array.from(r.removedNodes).some((n) => n.id === 'status'))) {
            marks.overlayGone = performance.now();
            overlay.disconnect();
        }
    });
    overlay.observe(document, {childList: true, subtree: true});
    for (const name of ['instantiateStreaming', 'instantiate']) {
        const instantiate = WebAssembly[name];
        if (!instantiate) continue;
        WebAssembly[name] = function (...args) {
            marks.wasmStart ??= performance.now();
            const promise = instantiate.apply(this, args);
            promise.then(() => marks.wasmReady = performance.now(), () => {});
            return promise;
        };
    }
    const raf = window.requestAnimationFrame.bind(window);
    window.requestAnimationFrame = (callback) => {
        if (callback.name !== 'MainLoop_runner') return raf(callback);
        window.requestAnimationFrame = raf;
        marks.engineScheduled = performance.now();
        return raf((time) => {
            marks.engineFrameStart = performance.now();
            callback(time);
            marks.engineFrame = performance.now();
        });
    };
})();"""

COLLECT = """() => {
    const nav = performance.getEntriesByType('navigation')[0];
    const entries = [nav, ...performance.getEntriesByType('resource')];
    const resources = entries.map((r) => ({
        path: new URL(r.name).pathname, start: r.startTime, ttfb: r.responseStart,
        end: r.responseEnd, encoded: r.encodedBodySize, decoded: r.decodedBodySize,
        transferred: r.transferSize, tcp: r.secureConnectionStart > 0
            ? r.secureConnectionStart - r.connectStart : r.connectEnd - r.connectStart,
        protocol: r.nextHopProtocol,
    }));
    // A worker downloads the engine; its clock starts later than the page's.
    const engine = window.__ssokEngine?.timing;
    if (engine) {
        const shift = engine.origin - performance.timeOrigin;
        resources.push({path: new URL('index.wasm', location.href).pathname, start: engine.start + shift,
            ttfb: engine.start + shift, end: engine.end + shift, encoded: engine.encoded,
            decoded: engine.decoded, transferred: engine.transferred, tcp: 0, protocol: 'worker'});
    }
    return {marks: window.__ssokLoad, resources};
}"""


@contextmanager
def pages_server(directory: Path):
    files = {}
    for path in directory.iterdir():
        if not path.is_file() or path.suffix not in TYPES:
            continue
        raw = path.read_bytes()
        compressed = gzip.compress(raw, compresslevel=6, mtime=0) if path.suffix != ".png" else None
        files["/" + path.name] = (TYPES[path.suffix], raw, compressed)
    assert "/index.html" in files

    class Handler(BaseHTTPRequestHandler):
        protocol_version = "HTTP/1.1"

        def do_GET(self):  # noqa: N802
            route = urlsplit(self.path).path
            item = files.get("/index.html" if route == "/" else route)
            if item is None:
                self.send_error(404)
                return
            mime, raw, compressed = item
            gzip_allowed = "gzip" in {value.strip() for value in self.headers.get("Accept-Encoding", "").split(",")}
            payload = compressed if gzip_allowed and compressed is not None else raw
            self.send_response(200)
            self.send_header("Content-Type", mime)
            self.send_header("Content-Length", str(len(payload)))
            self.send_header("Cache-Control", "max-age=600")
            if compressed is not None:
                self.send_header("Vary", "Accept-Encoding")
            if payload is compressed:
                self.send_header("Content-Encoding", "gzip")
            self.end_headers()
            self.wfile.write(payload)

        def log_message(self, *_):
            pass

    with ThreadingHTTPServer(("127.0.0.1", 0), Handler) as server:
        thread = Thread(target=server.serve_forever, daemon=True)
        thread.start()
        try:
            yield f"http://127.0.0.1:{server.server_port}/"
        finally:
            server.shutdown()
            thread.join()


def body_goodput(resources):
    """Aggregate transfer over the union of response-body intervals, not their sum."""
    packs = sorted((r for r in resources if r["path"].endswith(("/index.wasm", "/index.pck"))),
                   key=lambda row: row["ttfb"])
    last_end = elapsed = size = 0
    for row in packs:
        elapsed += max(0, row["end"] - max(row["ttfb"], last_end))
        last_end = max(row["end"], last_end)
        size += row["encoded"]
    assert len(packs) >= 2 and elapsed > 0 and size > 0, packs
    return size * 8 / elapsed / 1000


def measure(chromium, url, profile, *, title_marker, executable, software):
    # A separate browser process also gives a new profile, connection pool and code cache.
    browser = chromium.launch(headless=True, executable_path=executable, args=SWIFTSHADER if software else [])
    try:
        context = browser.new_context(locale="en-US", viewport={"width": 1400, "height": 950},
                                      service_workers="block")
        page = context.new_page()
        errors = []
        page.on("pageerror", lambda exc: errors.append(str(exc)))
        page.on("console", lambda m: errors.append(m.text)
                if m.type == "error" or m.text.startswith(("ERROR:", "SCRIPT ERROR:")) else None)
        page.add_init_script(INIT)
        if profile:
            cdp = context.new_cdp_session(page)
            cdp.send("Network.enable")
            cdp.send("Network.emulateNetworkConditions", {
                "offline": False, "latency": profile["rtt_ms"],
                "downloadThroughput": profile["down_mbps"] * 125000,
                "uploadThroughput": profile["up_mbps"] * 125000,
            })
            if profile["cpu"] > 1:
                cdp.send("Emulation.setCPUThrottlingRate", {"rate": profile["cpu"]})
        page.goto(url, wait_until="commit", timeout=90000)
        try:
            page.wait_for_function(
                "() => window.__ssokLoad?.engineFrame && window.__ssokLoad.wasmReady "
                "&& !document.getElementById('status')" +
                (" && window.__ssokLoad.titleFrame && window.__ssokLoad.overlayGone" if title_marker else ""),
                timeout=90000)
        except PlaywrightTimeout as exc:
            raise RuntimeError(f"Startup timed out: {page.evaluate(COLLECT)}; errors={errors}") from exc
        run = page.evaluate(COLLECT)
        assert not errors, errors
        assert all(r["transferred"] > 0 for r in run["resources"]
                   if r["path"].endswith(("/index.pck", "/index.wasm"))), "Warm or opaque startup resource"
        return run
    finally:
        browser.close()


def phases(run):
    marks = run["marks"]
    # Deferred packs download behind the title and are not part of the startup.
    required = [r for r in run["resources"] if r["path"].endswith(("/index.wasm", "/index.pck", "/index.js"))]
    downloaded = max(r["end"] for r in required)
    wasm_end = next(r["end"] for r in required if r["path"].endswith(".wasm"))
    result = {
        "download": downloaded,
        "wasm_wall": marks["wasmReady"] - marks["wasmStart"],
        "wasm_tail": max(0, marks["wasmReady"] - wasm_end),
        "wasm_on_critical_path": max(0, marks["wasmReady"] - downloaded),
        "engine_boot": marks["engineFrame"] - max(downloaded, marks["wasmReady"]),
        "engine_frame": marks["engineFrame"],
    }
    if "titleFrame" in marks:
        result["first_input"] = max(marks["titleFrame"], marks["engineFrame"], marks["overlayGone"])
        result["game_to_input"] = result["first_input"] - marks["engineFrame"]
    return result


def stats(values):
    return {"median": round(median(values), 3), "min": round(min(values), 3), "max": round(max(values), 3)}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--before", type=Path)
    parser.add_argument("--after", type=Path)
    parser.add_argument("--official", help="Calibrate against this Pages URL instead of using local inputs")
    parser.add_argument("--profiles", type=Path, help="Profile JSON from an official run")
    parser.add_argument("--runs", type=int, default=5)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--executable")
    parser.add_argument("--hardware", action="store_true", help="Use Chromium's GPU selection instead of SwiftShader")
    parser.add_argument("--engine-only", action="store_true", help="Only wait for the external engine marker")
    args = parser.parse_args()
    if args.runs < 5:
        parser.error("At least five cold runs per condition are required")
    if not args.official and not (args.before and args.profiles):
        parser.error("Pass --official or --before and --profiles")
    results = {"runs": {}}
    args.output.parent.mkdir(parents=True, exist_ok=True)

    def record(label, url, profile=None):
        run = measure(playwright.chromium, url, profile, title_marker=not (args.engine_only or args.official),
                      executable=args.executable, software=not args.hardware)
        run["ms"] = phases(run)
        results["runs"].setdefault(label, []).append(run)
        args.output.write_text(json.dumps(results, indent=2), encoding="utf-8")
        print(label, len(results["runs"][label]), json.dumps(run["ms"]), flush=True)

    with sync_playwright() as playwright:
        if args.official:
            for _ in range(args.runs):
                record("official", args.official)
            runs = results["runs"]["official"]
            goodputs = [body_goodput(r["resources"]) for r in runs]
            tcp = [r["resources"][0]["tcp"] for r in runs if r["resources"][0]["tcp"] > 0]
            if not tcp:
                raise RuntimeError("No fresh TCP handshake was exposed by Chromium")
            main_profile = {"down_mbps": round(median(goodputs), 1),
                            "up_mbps": 100, "rtt_ms": round(median(tcp), 1), "cpu": 1}
            results["calibration"] = {"body_mbps": stats(goodputs), "tcp_ms": stats(tcp)}
            results["profiles"] = {"main": main_profile,
                                   "slow-net": {"down_mbps": 20, "up_mbps": 5, "rtt_ms": 40, "cpu": 1},
                                   "slow-cpu": main_profile | {"cpu": 4}}
        else:
            results["profiles"] = json.loads(args.profiles.read_text(encoding="utf-8"))["profiles"]
            with pages_server(args.before) as before:
                after_server = pages_server(args.after) if args.after else None
                if after_server:
                    with after_server as after:
                        for name, profile in results["profiles"].items():
                            for i in range(args.runs):
                                variants = [("before", before), ("after", after)]
                                for variant, url in variants[::(-1 if i % 2 else 1)]:
                                    record(f"{name}/{variant}", url, profile)
                else:
                    for name, profile in results["profiles"].items():
                        for _ in range(args.runs):
                            record(f"{name}/before", before, profile)
    results["summary"] = {label: {key: stats([r["ms"][key] for r in runs]) for key in runs[0]["ms"]}
                          for label, runs in results["runs"].items()}
    args.output.write_text(json.dumps(results, indent=2), encoding="utf-8")


if __name__ == "__main__":
    main()
