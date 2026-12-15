#!/usr/bin/env python3
"""Exercise the four gallery missions through the exported title and real canvas input."""

from __future__ import annotations

import argparse
from functools import partial
from http.server import ThreadingHTTPServer
import json
from pathlib import Path
import socket
import threading

from playwright.sync_api import TimeoutError as BrowserTimeout, sync_playwright

from browser_smoke import Handler, capture_view
from browser_campaign_calibration import install_prerequisites


def near_miss(stage: str, source: str) -> str:
    drive = "left = Motor(pin0, pin8)\nright = Motor(pin12, pin16)\n"
    if stage == "2-5":
        return drive + "left.forward(18)\nright.forward(18)\nsleep(4300)\nstop()\n"
    if stage == "2-6":
        return source.split("left.backward", 1)[0] + "stop()\nsleep(1000)\n"
    if stage == "2-10":
        return source.split("sleep(2680)", 1)[0] + "sleep(1350)\nantenna.write_relative(0)\nsleep(1500)\nstop()\n"
    return source.replace("dark = ticket.is_dark()", "dark = True")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--directory", type=Path, default=Path("build/gallery-web"))
    parser.add_argument("--output", type=Path, default=Path("build/browser-gallery"))
    parser.add_argument("--executable")
    parser.add_argument("--locale", default="en-US")
    parser.add_argument("--screens-only", action="store_true", help="Capture the middle school map and ribbon starter")
    parser.add_argument("--late-only", action="store_true", help="Test 2-10 and 2-12 and their existing prerequisites")
    parser.add_argument("--skip-manual-build", action="store_true", help="Only exercise the visible reference-build route")
    parser.add_argument("--progress", type=Path, help="Native prerequisite clears when running on the combined campaign")
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    server = ThreadingHTTPServer(("127.0.0.1", 0), partial(Handler, directory=str(args.directory.resolve())))
    thread = threading.Thread(target=server.serve_forever, daemon=True)
    thread.start()
    address = f"http://127.0.0.1:{server.server_port}/"
    result: dict = {"port": server.server_port, "locale": args.locale, "missions": {}, "browser_errors": []}
    try:
        with sync_playwright() as playwright:
            browser = playwright.chromium.launch(headless=True, executable_path=args.executable,
                args=["--enable-unsafe-swiftshader", "--use-gl=angle", "--use-angle=swiftshader"])
            context = browser.new_context(viewport={"width": 1400, "height": 950}, locale=args.locale,
                permissions=["clipboard-read", "clipboard-write"])
            page = context.new_page()
            clipboard = context.new_page()
            clipboard.route("**/__gallery_clipboard__", lambda route: route.fulfill(body="Gallery learner clipboard"))
            clipboard.goto(address + "__gallery_clipboard__")
            result["chromium"] = browser.version
            cdp = browser.new_browser_cdp_session()
            launch = cdp.send("Browser.getBrowserCommandLine")["arguments"]
            cdp.detach()
            profile = Path(next(arg.split("=", 1)[1] for arg in launch if arg.startswith("--user-data-dir=")))
            result["profile"] = profile.name

            def record(message):
                text = message.text
                if message.type == "error" or text.startswith(("ERROR:", "SCRIPT ERROR:")):
                    result["browser_errors"].append(text)

            page.on("console", record)
            page.on("pageerror", lambda error: result["browser_errors"].append(str(error)))

            def wait(expr, arg=None, timeout=40000):
                return page.wait_for_function(expr, arg=arg, timeout=timeout).json_value()

            def audit():
                return page.evaluate("window.__ssokCampaign")

            def source():
                return page.evaluate("window.__ssokLearning.scene.source")

            def coords(section, key, scope="__ssokCampaign", timeout=15000):
                return wait("([scope, section, key]) => window[scope]?.[section]?.[key]?.length === 2 "
                            "&& window[scope][section][key]", [scope, section, key], timeout)

            def click(section, key, scope="__ssokCampaign"):
                page.mouse.click(*coords(section, key, scope))
                page.wait_for_timeout(420)

            def route(key):
                height = page.viewport_size["height"]
                for _ in range(4):
                    x, y = coords("points", key, "__ssokRoute")
                    if 20 <= y <= height - 20:
                        page.mouse.click(x, y)
                        page.wait_for_timeout(420)
                        return
                    # The Godot map scrolls on the canvas rather than the HTML page.
                    page.mouse.move(x, height * 0.60)
                    page.mouse.wheel(0, y - height * 0.65)
                    page.wait_for_timeout(450)
                raise AssertionError(f"Could not scroll {key} into the map viewport")

            def shot(name):
                capture_view(page, args.output / f"{name}.png")

            def enter(stage):
                route(stage)
                wait("id => window.__ssokCampaign?.id === id && window.__ssokCampaign.result.status === 'idle'", stage)

            def back():
                if audit()["controls"]["retry"]:
                    page.keyboard.press("Escape")
                    wait("() => !window.__ssokCampaign?.controls?.retry?.length")
                click("controls", "exit")
                wait("() => Object.keys(window.__ssokRoute?.points || {}).includes('2-5')")

            def choose_menu(index=0):
                click("controls", "menu")
                for _ in range(index + 1):
                    page.keyboard.press("ArrowDown")
                page.keyboard.press("Enter")
                click("controls", "confirm_reset" if index else "confirm")

            def edit(value):
                clipboard.bring_to_front()
                clipboard.evaluate("value => navigator.clipboard.writeText(value)", value)
                page.bring_to_front()
                click("controls", "code")
                if not audit()["controls"]["editor"]:
                    click("controls", "code_tab")
                click("controls", "editor")
                page.keyboard.press("Control+A")
                page.keyboard.press("Control+V")
                wait("s => window.__ssokLearning?.scene?.source?.trim() === s.trim()", value)

            def run(status):
                click("controls", "run")
                wait("() => ['success', 'not_met', 'indeterminate'].includes(window.__ssokCampaign?.result?.status) "
                     "&& window.__ssokCampaign.controls.retry.length === 2", timeout=90000)
                seen = audit()
                assert seen["result"]["status"] == status, (seen["id"], seen["result"])
                return seen

            def attach_sensor(hole):
                before = audit()
                click("tray", "kit_line_sensor_low")
                at = coords("holes", "kit_mount_dash/" + hole)
                page.mouse.move(*at)
                wait("hole => window.__ssokCampaign?.attachment_preview?.target === hole", hole)
                if audit()["attachment_preview"]["anchor"] != "mount_1_back":
                    page.keyboard.press("F")
                    wait("() => window.__ssokCampaign?.attachment_preview?.anchor === 'mount_1_back'")
                # A committed mechanical link is the language-independent acknowledgement.
                page.wait_for_timeout(400)
                page.mouse.click(*at)
                wait("count => window.__ssokCampaign?.link_count === count + 1 && !window.__ssokCampaign.held",
                     before["link_count"])

            def manual_ribbon(solution):
                choose_menu(1)
                wait("() => window.__ssokCampaign?.part_count === 11")
                click("controls", "assembly")
                # Mount the right sensor first to verify that wiring suggestions follow the
                # attachment hole rather than the order of pieces in the graph.
                attach_sensor("right_sensor_front")
                attach_sensor("left_sensor_front")
                shot("2-5-sensors-attached")
                click("controls", "wiring")
                for key in ("pin_1/signal_pin", "pin_2/signal_pin", "power_out_1/power_in", "power_out_2/power_in"):
                    before = audit()["link_count"]
                    click("wire_buttons", key)
                    wait("n => window.__ssokCampaign?.link_count === n + 1", before)
                shot("2-5-sensors-wired")
                edit(solution)

            try:
                # The uninstrumented default URL must boot too. No direct scene loading or
                # writing to probe objects, game storage, the graph or the runtime.
                page.goto(address, timeout=120000)
                wait("() => !!document.querySelector('canvas') && !document.querySelector('#status')", timeout=120000)
                shot("default-title")
                if args.progress:
                    result["seeded_native_clears"] = install_prerequisites(page, args.directory, args.progress, {"2-4", "2-8"})
                page.goto(address + "?ssok_verify=1&ssok_workshop=0", timeout=120000)
                route("play")
                route("world_1")
                shot("middle-map")
                if args.screens_only:
                    stages = ("2-5",)
                elif args.late_only:
                    stages = ("2-9", "2-10", "2-11", "2-12")
                else:
                    stages = ("2-5", "2-6", "2-9", "2-10", "2-11", "2-12")
                for stage in stages:
                    print("Gallery Web stage", stage, flush=True)
                    enter(stage)
                    is_gallery = stage not in ("2-9", "2-11")
                    if is_gallery:
                        shot(stage + "-starter")
                    if args.screens_only:
                        result["actual_locale"] = page.evaluate("window.__ssokInterface.locale")
                        assert result["actual_locale"].split("_")[0] == args.locale.split("-")[0]
                        break
                    choose_menu()
                    wait("() => window.__ssokLearning?.scene?.source?.includes('sleep') && "
                         "!window.__ssokCampaign?.controls?.confirm?.length")
                    solution = source()
                    if not is_gallery:
                        result["missions"][stage] = {"prerequisite": run("success")["result"]}
                        back()
                        continue
                    if stage == "2-5" and not args.skip_manual_build:
                        manual_ribbon(solution)
                    assert audit()["result"]["status"] == "idle", "Loading or assembling never starts a run"
                    edit(near_miss(stage, solution))
                    failed = run("not_met")
                    assert not failed["cleared"], "A near miss cannot save a clear"
                    result["missions"][stage] = {"near": failed["result"], "near_trials": failed["trials"]}
                    shot(stage + "-near")
                    click("controls", "retry")
                    wait("() => !window.__ssokCampaign?.controls?.retry?.length && !window.__ssokLearning?.scene?.run_mode")
                    assert audit()["link_count"] == failed["link_count"] and source().strip() == near_miss(stage, solution).strip()
                    edit(solution)
                    passed = run("success")
                    assert passed["cleared"], "A complete attempt must save a clear"
                    result["missions"][stage].update(clear=passed["result"], trials=passed["trials"])
                    shot(stage + "-clear")
                    if stage == "2-12":
                        trials = passed["trials"]
                        assert len(trials) == 2 and trials[0]["workspace_key"] == trials[1]["workspace_key"]
                        assert [trial["measurements"][0]["details"]["ticket"] for trial in trials] == ["dark", "light"]
                        assert [trial["measurements"][0]["details"]["ticket"] for trial in failed["trials"]] == ["dark"]
                    back()
                    enter(stage)
                    assert source().strip() == solution.strip(), "Reopening must preserve the corrected program"
                    back()
            except (AssertionError, BrowserTimeout) as error:
                result["failure"] = repr(error)
                result["last_observation"] = audit()
                shot("failure")
                raise
            finally:
                context.close()
                browser.close()
                result["profile_removed"] = not profile.exists()
    finally:
        server.shutdown()
        thread.join(timeout=5)
        server.server_close()
        with socket.socket() as probe:
            probe.settimeout(1)
            result["listener_closed"] = not thread.is_alive() and probe.connect_ex(("127.0.0.1", result["port"])) != 0
        (args.output / "result.json").write_text(json.dumps(result, indent=2) + "\n", encoding="utf-8")
    if result["browser_errors"]:
        raise SystemExit(f"{len(result['browser_errors'])} browser errors, see result.json")
    if not result["listener_closed"] or not result["profile_removed"]:
        raise SystemExit("The task's browser profile or loopback listener is still present.")


if __name__ == "__main__":
    main()
