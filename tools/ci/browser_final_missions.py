#!/usr/bin/env python3
"""Exercise the final campaign missions with real Chromium input and read-only evidence."""

from __future__ import annotations

import argparse
from functools import partial
from http.server import ThreadingHTTPServer
import json
from pathlib import Path
from tempfile import TemporaryDirectory
from threading import Thread

from playwright.sync_api import sync_playwright
from browser_smoke import Handler, capture_view
from browser_campaign_calibration import install_prerequisites


IDS = ("3-9", "3-11", "3-12")
NEAR_MISSES = {
    "3-9": ("range(290)", "range(93)"),
    "3-11": ("antenna.write_relative(0)", "antenna.write_relative(90)"),
    "3-12": ("sleep(2400)", "sleep(120)"),
}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--directory", type=Path, default=Path("build/final-web"))
    parser.add_argument("--output", type=Path, default=Path("build/browser-final-missions"))
    parser.add_argument("--executable")
    parser.add_argument("--locale", default="en-US")
    parser.add_argument("--missions", nargs="+", choices=IDS, default=IDS)
    parser.add_argument("--progress", type=Path, help="Use only a native 3-7 clear, then play 3-8 through 3-12 in order")
    args = parser.parse_args()
    if args.progress and tuple(args.missions) != IDS:
        parser.error("--progress exercises the full sequence from 3-8 to 3-12")
    sequence = ("3-8", "3-9", "3-10", "3-11", "3-12") if args.progress else args.missions
    args.output.mkdir(parents=True, exist_ok=True)
    server = ThreadingHTTPServer(("127.0.0.1", 0), partial(Handler, directory=str(Path(args.directory).resolve())))
    port = server.server_port
    worker = Thread(target=server.serve_forever, daemon=True)
    worker.start()
    errors, evidence, seeded = [], {}, []
    address = f"http://127.0.0.1:{port}"
    profile = TemporaryDirectory(prefix="ssok-final-chromium-")
    try:
        with sync_playwright() as playwright:
            context = playwright.chromium.launch_persistent_context(profile.name, headless=True,
                executable_path=args.executable, viewport={"width": 1400, "height": 950}, locale=args.locale,
                permissions=["clipboard-read", "clipboard-write"],
                args=["--enable-unsafe-swiftshader", "--use-gl=angle", "--use-angle=swiftshader"])
            page = None
            try:
                page = context.pages[0]
                clipboard = context.new_page()
                clipboard.route("**/__clipboard__", lambda route: route.fulfill(body="Local synthetic learner program"))
                clipboard.goto(address + "/__clipboard__")
                page.on("pageerror", lambda error: errors.append(str(error)))
                page.on("console", lambda msg: errors.append(msg.text)
                        if msg.type == "error" or msg.text.startswith(("ERROR:", "SCRIPT ERROR:")) else None)
                if args.progress:
                    seeded = install_prerequisites(page, args.directory, args.progress, {"3-7"})
                page.goto(address + "/?ssok_verify=1&ssok_workshop=0", timeout=120000)

                def wait(expression, arg=None, timeout=180000):
                    return page.wait_for_function(expression, arg=arg, timeout=timeout).json_value()

                def click(name, route=False):
                    scope = "__ssokRoute" if route else "__ssokCampaign"
                    section = "points" if route else "controls"
                    def point():
                        return wait("([scope, section, key]) => window[scope]?.[section]?.[key]?.length === 2 "
                                    "&& window[scope][section][key]", [scope, section, name], 20000)
                    pos = point()
                    for _ in range(5):
                        if not route or 40 < pos[1] < 925:
                            break
                        page.mouse.move(700, 800)
                        page.mouse.wheel(0, 470 if pos[1] > 925 else -470)
                        page.wait_for_timeout(700)
                        pos = point()
                    page.mouse.click(*pos)
                    page.wait_for_timeout(450)

                def audit():
                    return page.evaluate("window.__ssokCampaign")

                def write_source(source):
                    clipboard.bring_to_front()
                    clipboard.evaluate("source => navigator.clipboard.writeText(source)", source)
                    page.bring_to_front()
                    if not audit()["controls"]["editor"]:
                        if not audit()["controls"]["code_tab"]:
                            click("code")
                        click("code_tab")
                    click("editor")
                    page.keyboard.press("Control+A", delay=70)
                    page.keyboard.press("Control+V", delay=70)
                    wait("source => window.__ssokLearning?.scene?.source === source", source)

                def attempt():
                    click("run")
                    wait("() => ['success', 'not_met', 'indeterminate'].includes(window.__ssokCampaign?.result?.status) "
                         "&& window.__ssokCampaign.controls.retry.length === 2")
                    return audit()

                for index, id in enumerate(sequence):
                    print("High school Web stage", id, flush=True)
                    current = evidence[id] = {}
                    if not audit() or audit().get("id") != id:
                        screen = wait("() => window.__ssokRoute?.screen")
                        if screen == "title":
                            click("play", route=True)
                            click("world_2", route=True)
                        click(id, route=True)
                    wait("id => window.__ssokCampaign?.id === id", id)
                    assert audit()["result"]["status"] == "idle" and not audit()["cleared"]
                    current["starter"] = audit()
                    click("menu")
                    page.keyboard.press("ArrowDown")
                    page.keyboard.press("Enter")
                    click("confirm")
                    source = wait("() => window.__ssokLearning?.scene?.source?.includes('Motor(pin0') "
                                  "&& window.__ssokLearning.scene.source")
                    assert audit()["result"]["status"] == "idle", "Showing a solution must not start it"
                    if id not in IDS:
                        current["prerequisite_clear"] = attempt()
                        assert current["prerequisite_clear"]["cleared"], current["prerequisite_clear"]["result"]
                        capture_view(page, args.output / f"{id}-prerequisite.png")
                        click("next")
                        wait("id => window.__ssokCampaign?.id === id", sequence[index + 1])
                        continue
                    if id == "3-12":
                        assert "dark = eye.is_dark()" in source
                        write_source(source.replace("dark = eye.is_dark()", "dark = True"))
                        first_only = current["first_layout_only"] = attempt()
                        assert len(first_only["trials"]) == 1 and first_only["trials"][0]["success"] and not first_only["cleared"], first_only
                        capture_view(page, args.output / f"{id}-first-layout-only.png")
                        click("retry")
                        wait("() => window.__ssokCampaign?.result?.status === 'idle' && !window.__ssokCampaign.trials.length")
                    before, after = NEAR_MISSES[id]
                    assert before in source
                    write_source(source.replace(before, after))
                    current["near"] = attempt()
                    capture_view(page, args.output / f"{id}-near.png")
                    near = current["near"]["result"]
                    assert near["status"] == "not_met" and not current["near"]["cleared"], near
                    if id == "3-9":
                        assert len(near["events"]) == 3, near
                    elif id == "3-11":
                        assert near["reason"] == "relay_contact" and near["wall_contact"], near
                    else:
                        assert len(near["events"]) == 4 and near["observed"]["inside"], near
                    click("retry")
                    wait("() => window.__ssokCampaign?.result?.status === 'idle' && !window.__ssokCampaign.trials.length")
                    assert audit()["link_count"] == current["near"]["link_count"], "Retry changed the assembly"
                    write_source(source)
                    current["clear"] = attempt()
                    capture_view(page, args.output / f"{id}-clear.png")
                    assert current["clear"]["result"]["status"] == "success" and current["clear"]["cleared"], current["clear"]["result"]
                    assert len(current["clear"]["trials"]) == 2
                    assert all(trial["success"] for trial in current["clear"]["trials"])
                    first, second = current["clear"]["trials"]
                    if args.progress:
                        assert first["workspace_key"] and first["workspace_key"] == second["workspace_key"]
                    current["locale"] = page.evaluate("window.__ssokInterface.locale")
                    following = sequence[index + 1] if index + 1 < len(sequence) else None
                    if following and (args.progress or (id == "3-11" and following == "3-12")):
                        click("next")
                        wait("id => window.__ssokCampaign?.id === id", following)
                    else:
                        click("retry")
                        click("exit")
                        wait("() => window.__ssokRoute?.screen === 'stages'")
                        if args.progress:
                            click(id, route=True)
                            wait("id => window.__ssokCampaign?.id === id && window.__ssokCampaign.result.status === 'idle'", id)
                            reopened = audit()
                            assert reopened["cleared"] and reopened["source"] == source
                            assert reopened["link_count"] == current["clear"]["link_count"]
                            current["restored"] = True
            except Exception:
                if page is not None:
                    evidence["interrupted_at"] = page.evaluate("({route: window.__ssokRoute, campaign: window.__ssokCampaign})")
                    capture_view(page, args.output / "interrupted.png")
                raise
            finally:
                context.close()
    finally:
        server.shutdown()
        worker.join(timeout=5)
        server.server_close()
        profile.cleanup()
        (args.output / "result.json").write_text(json.dumps({"attempts": evidence, "errors": errors, "seeded_native_clears": seeded,
            "server_port": port, "server_closed": server.socket.fileno() == -1, "server_thread_stopped": not worker.is_alive(),
            "profile_removed": not Path(profile.name).exists()},
            indent=2), encoding="utf-8")
        print(json.dumps({"missions": list(evidence), "errors": errors, "closed_port": port}))
    if errors:
        raise SystemExit(1)


if __name__ == "__main__":
    main()
