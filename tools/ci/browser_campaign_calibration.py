#!/usr/bin/env python3
"""Check physical near misses and successes through the shipped Web UI."""

from __future__ import annotations

import argparse
from functools import partial
from http.server import ThreadingHTTPServer
import json
from pathlib import Path
import re
import threading

from playwright.sync_api import sync_playwright

from browser_smoke import Handler, capture_view


ROOT = Path(__file__).resolve().parents[2]
NEAR_CASES = ROOT / "tests/fixtures/campaign_calibration_near.json"


def candidate_fixture(source: Path, targets: list[str]) -> dict:
    """Load genuine prerequisite clears from the native suite, not target results."""
    saved = json.loads(source.read_text(encoding="utf-8"))
    assert saved["format"] == "ssok-progress" and saved["version"] == 2
    return {"format": "ssok-progress", "version": 2, "workspaces": {}, "visits": {},
            "cleared": {key: True for key, value in saved["cleared"].items() if value is True and key not in targets},
            "solutions": {}}


def patched_html(path: Path, saved: dict) -> str:
    html = path.read_text(encoding="utf-8")
    marker = "const engine = new Engine(GODOT_CONFIG);"
    assert html.count(marker) == 1
    body = json.dumps(json.dumps(saved, ensure_ascii=True))
    loader = """
const startWithFixture = engine.startGame.bind(engine);
engine.startGame = async (options) => {
    const bytes = new TextEncoder().encode(%s).buffer;
    await engine.preloadFile(bytes, "/userfs/godot/app_userdata/ssok/progress.json");
    return startWithFixture(options);
};
""" % body
    return html.replace(marker, marker + loader)


def install_prerequisites(page, directory: Path, progress: Path, allowed: set[str]) -> list[str]:
    """Replay only explicitly required prior native clears into this test's fresh profile."""
    loaded = candidate_fixture(progress, [])
    loaded["cleared"] = {key: value for key, value in loaded["cleared"].items() if key in allowed}
    assert set(loaded["cleared"]) == allowed, ("Native prerequisite clear is missing", allowed - loaded["cleared"].keys())
    html = patched_html(directory / "index.html", loaded)
    page.route(re.compile(r"/(?:index\.html)?\?ssok_verify=1(?:&|$)"),
               lambda route: route.fulfill(content_type="text/html", body=html))
    return sorted(loaded["cleared"])


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--directory", type=Path, default=ROOT / "build/campaign-web")
    parser.add_argument("--output", type=Path, default=ROOT / "build/browser-calibration")
    parser.add_argument("--progress", type=Path, required=True)
    parser.add_argument("--ids", default="")
    parser.add_argument("--executable")
    args = parser.parse_args()
    cases = json.loads(NEAR_CASES.read_text(encoding="utf-8"))
    targets = args.ids.split(",") if args.ids else list(cases)
    fixture = candidate_fixture(args.progress, targets)
    args.output.mkdir(parents=True, exist_ok=True)
    server = ThreadingHTTPServer(("127.0.0.1", 0), partial(Handler, directory=str(args.directory.resolve())))
    thread = threading.Thread(target=server.serve_forever, daemon=True)
    thread.start()
    origin = f"http://127.0.0.1:{server.server_port}"
    audit = {"attempts": {}, "errors": [], "seeded_native_clears": sorted(fixture["cleared"])}
    try:
        with sync_playwright() as playwright:
            browser = playwright.chromium.launch(headless=True, executable_path=args.executable,
                args=["--enable-unsafe-swiftshader", "--use-gl=angle", "--use-angle=swiftshader"])
            context = browser.new_context(viewport={"width": 1280, "height": 840}, locale="en-US",
                                          permissions=["clipboard-read", "clipboard-write"])
            page = context.new_page()
            page.on("pageerror", lambda error: audit["errors"].append(str(error)))
            page.on("console", lambda message: audit["errors"].append(message.text)
                    if message.type == "error" or message.text.startswith(("ERROR:", "SCRIPT ERROR:")) else None)
            html = patched_html(args.directory / "index.html", fixture)
            page.route("**/index.html?**", lambda route: route.fulfill(content_type="text/html", body=html))
            page.goto(origin + "/index.html?ssok_verify=1&ssok_workshop=0", timeout=100000)

            def wait(expression, arg=None, timeout=24000):
                return page.wait_for_function(expression, arg=arg, timeout=timeout).json_value()

            def current():
                return page.evaluate("window.__ssokCampaign")

            def shot(name):
                capture_view(page, args.output / (name + ".png"))

            def ctrl(key):
                coords = wait("key => window.__ssokCampaign?.controls?.[key]?.length === 2 "
                              "&& window.__ssokCampaign.controls[key]", key)
                page.mouse.click(*coords)
                page.wait_for_timeout(310)

            def route(key):
                coords = wait("key => window.__ssokRoute?.points?.[key]?.length === 2 && window.__ssokRoute.points[key]", key)
                for _ in range(6):
                    if 10 < coords[1] < 815:
                        page.mouse.click(*coords)
                        page.wait_for_timeout(450)
                        return
                    page.mouse.move(680, 680)
                    page.mouse.wheel(0, coords[1] - 500)
                    page.wait_for_timeout(240)
                    coords = page.evaluate("(key) => window.__ssokRoute.points[key]", key)
                raise AssertionError(f"Cannot bring {key} into view")

            def open_stage(id):
                route("world_" + str(int(id[0]) - 1))
                route(id)
                wait("id => window.__ssokCampaign?.id === id", id)

            def solution():
                ctrl("menu")
                page.keyboard.press("ArrowDown")
                page.keyboard.press("Enter")
                ctrl("confirm")

            def edit_source(program):
                if not current()["controls"]["editor"]:
                    ctrl("code")
                    if not current()["controls"]["editor"]:
                        ctrl("code_tab")
                ctrl("editor")
                page.evaluate("(program) => navigator.clipboard.writeText(program)", program)
                page.keyboard.press("Control+a")
                page.keyboard.press("Control+v")
                wait("(program) => window.__ssokCampaign?.source?.trim() === program.trim()", program)

            def play():
                ctrl("run")
                wait("() => ['success', 'not_met', 'indeterminate'].includes(window.__ssokCampaign?.result?.status) "
                     "&& window.__ssokCampaign.controls.retry.length === 2", timeout=85000)
                return current()

            route("play")
            for id in targets:
                report = audit["attempts"].setdefault(id, {})
                step = "open"
                try:
                    open_stage(id)
                    assert current()["result"]["status"] == "idle" and not current()["cleared"], "Not a fresh uncleared stage"
                    step = "load reference"
                    solution()
                    answer = wait("() => window.__ssokCampaign?.source")
                    miss = answer
                    for old, new in cases.get(id, []):
                        assert old in miss, old
                        miss = miss.replace(old, new)
                    if miss != answer:
                        step = "enter near-miss source"
                        edit_source(miss)
                        step = "run near miss"
                        near = play()
                        report["near"] = near["result"]
                        report["near_trials"] = near["trials"]
                        assert near["result"]["status"] == "not_met" and near["result"]["measurements"] and not near["cleared"], near["result"]
                        shot(id + "-near")
                        step = "retry and enter valid source"
                        ctrl("retry")
                        edit_source(answer)
                    step = "run valid attempt"
                    valid = play()
                    report["valid"] = valid["result"]
                    report["trials"] = valid["trials"]
                    assert valid["result"]["status"] == "success" and valid["cleared"], valid["result"]
                    shot(id + "-clear")
                    step = "reopen workspace"
                    ctrl("retry")
                    ctrl("exit")
                    wait("() => window.__ssokRoute?.screen === 'stages'")
                    open_stage(id)
                    assert current()["cleared"] and current()["result"]["status"] == "idle"
                    assert current()["source"].strip() == answer.strip() and current()["link_count"] == valid["link_count"]
                    report["restored"] = True
                    ctrl("exit")
                    wait("() => window.__ssokRoute?.screen === 'stages'")
                except Exception as error:
                    report["error"] = str(error)
                    report["step"] = step
                    report["last"] = current()
                    print(id, "FAIL", step, type(error).__name__, str(error)[:300], flush=True)
                    shot(id + "-error")
                    if current() and current()["controls"]["retry"]:
                        ctrl("retry")
                    if current() and current()["controls"]["exit"]:
                        ctrl("exit")
                else:
                    print(id, "PASS", flush=True)
            context.close()
            browser.close()
    finally:
        server.shutdown()
        thread.join(timeout=5)
        server.server_close()
        (args.output / "result.json").write_text(json.dumps(audit, indent=2), encoding="utf-8")
    if audit["errors"] or any("error" in item for item in audit["attempts"].values()):
        raise SystemExit(1)


if __name__ == "__main__":
    main()
