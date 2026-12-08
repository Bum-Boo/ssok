#!/usr/bin/env python3
"""Exercise the four field missions in the Web export through normal learner inputs."""

from __future__ import annotations

import argparse
from functools import partial
from http.server import ThreadingHTTPServer
import json
from pathlib import Path
import threading

from playwright.sync_api import sync_playwright

from browser_smoke import Handler, capture_view


NEAR_MISSES = {
    "3-4": ("misses < 4", "misses < 1", "field_pier_gap"),
    "3-5": ("d > 24", "d > 18", "field_vent_boundary"),
    "3-6": ("sleep(1900)", "sleep(1550)", "program_finished"),
    "3-7": ("needle.write_relative(-35)", "needle.write_relative(35)", "field_pointer_wrong"),
}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--directory", type=Path, default=Path("build/field-web"))
    parser.add_argument("--output", type=Path, default=Path("build/field-browser"))
    parser.add_argument("--locale", default="en-US")
    parser.add_argument("--width", type=int, default=1400)
    parser.add_argument("--height", type=int, default=950)
    parser.add_argument("--executable")
    parser.add_argument("--manual-sonar", action="store_true")
    parser.add_argument("--locale-matrix", action="store_true")
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    server = ThreadingHTTPServer(("127.0.0.1", 0), partial(Handler, directory=str(args.directory.resolve())))
    thread = threading.Thread(target=server.serve_forever, name="field-loopback", daemon=True)
    thread.start()
    base = f"http://127.0.0.1:{server.server_port}/"
    result: dict = {"base": base, "locale": args.locale, "attempts": {}, "errors": []}
    print(base, args.locale, flush=True)
    try:
        with sync_playwright() as playwright:
            browser = playwright.chromium.launch(headless=True, executable_path=args.executable,
                args=["--enable-unsafe-swiftshader", "--use-gl=angle", "--use-angle=swiftshader"])
            context = browser.new_context(viewport={"width": args.width, "height": args.height},
                                          locale=args.locale, permissions=["clipboard-read", "clipboard-write"])
            try:
                page = context.new_page()
                clip = context.new_page()
                clip.route("**/__field_clipboard__", lambda route: route.fulfill(body="Synthetic learner source"))
                clip.goto(base + "__field_clipboard__")
                page.on("pageerror", lambda error: result["errors"].append(str(error)))
                page.on("console", lambda msg: result["errors"].append(msg.text) if msg.type == "error" or msg.text.startswith(("SCRIPT ERROR:", "ERROR:")) else None)
                page.goto(base + "?ssok_verify=1&ssok_workshop=0", timeout=120000)
                page.bring_to_front()

                def wait(expression, arg=None, timeout=45000):
                    return page.wait_for_function(expression, arg=arg, timeout=timeout).json_value()

                def inspect():
                    return page.evaluate("window.__ssokCampaign")

                def point(group, key, scope="__ssokCampaign"):
                    return wait("([s,g,k]) => window[s]?.[g]?.[k]?.length === 2 && window[s][g][k]", [scope, group, key])

                def click(group, key, scope="__ssokCampaign"):
                    page.mouse.click(*point(group, key, scope))
                    page.wait_for_timeout(350)

                def route(key):
                    click("points", key, "__ssokRoute")

                def enter(id):
                    wait("id => window.__ssokCampaign?.id === id", id)
                    assert inspect()["result"]["status"] == "idle", f"{id} must not run on entry"
                    print(id, "idle", flush=True)

                def shot(name):
                    capture_view(page, args.output / f"{name}.png")

                def solution():
                    click("controls", "menu")
                    page.keyboard.press("ArrowDown")
                    page.keyboard.press("Enter")
                    click("controls", "confirm")
                    return wait("() => window.__ssokLearning?.scene?.source")

                def edit(source):
                    clip.bring_to_front()
                    clip.evaluate("text => navigator.clipboard.writeText(text)", source)
                    page.bring_to_front()
                    click("controls", "code")
                    click("controls", "code_tab")
                    click("controls", "editor")
                    page.keyboard.press("Control+A")
                    page.keyboard.press("Control+V")
                    wait("source => window.__ssokLearning?.scene?.source === source", source)

                def run():
                    click("controls", "run")
                    wait("() => ['success','not_met','indeterminate'].includes(window.__ssokCampaign?.result?.status) "
                         "&& window.__ssokCampaign.controls.retry.length === 2", timeout=65000)
                    sample = inspect()
                    return {"result": sample["result"], "trials": sample["trials"], "detail": sample["result_detail"]}

                route("play")
                route("world_2")
                shot("high-school")
                route("3-3")
                enter("3-3")
                solution()
                assert run()["result"]["status"] == "success", "Normal unlock path through 3-3 failed"
                click("controls", "next")
                for id, (original, changed, expected) in NEAR_MISSES.items():
                    enter(id)
                    shot(id + "-starter")
                    source = solution()
                    assert original in source, (id, source)
                    if id == "3-5" and args.manual_sonar:
                        click("controls", "menu")
                        page.keyboard.press("ArrowDown")
                        page.keyboard.press("ArrowDown")
                        page.keyboard.press("Enter")
                        click("controls", "reset_confirm")
                        parts = inspect()["part_count"]
                        click("controls", "assembly")
                        click("tray", "hc_sr04")
                        hole = point("holes", "kit_field_sonar_mount/mount_front")
                        page.mouse.move(*hole)
                        wait("() => window.__ssokCampaign?.preview?.target === 'mount_front'")
                        for _ in range(4):
                            if inspect()["preview"]["anchor"] == "kit_h0_back":
                                break
                            page.keyboard.press("Tab")
                            page.wait_for_timeout(270)
                        for _ in range(4):
                            preview = inspect()["preview"]
                            if not preview["blocked"] and preview["up"] > 0.98 and preview["forward_x"] > 0.98:
                                break
                            page.keyboard.press("R")
                            page.wait_for_timeout(270)
                        preview = inspect()["preview"]
                        assert not preview["blocked"] and preview["up"] > 0.98 and preview["forward_x"] > 0.98, preview
                        page.mouse.click(*hole)
                        wait("n => window.__ssokCampaign?.part_count === n + 1", parts)
                        shot(id + "-manual-attach")
                        click("controls", "wiring")
                        for port in ["trig_pin", "echo_pin", "power_in"]:
                            before = inspect()["link_count"]
                            click("wiring", "hc_sr04/" + port)
                            wait("n => window.__ssokCampaign?.link_count === n + 1", before)
                        shot(id + "-manual-wiring")
                    edit(source.replace(original, changed))
                    failure = run()
                    result["attempts"][id] = {"near_miss": failure}
                    assert failure["result"]["status"] == "not_met" and failure["result"]["reason"] == expected, (id, failure)
                    if id == "3-7":
                        assert len(failure["trials"]) == 1 and failure["trials"][0]["measurements"][0]["evidence"]["card_dark"], failure
                    shot(id + "-near-miss")
                    click("controls", "retry")
                    edit(source)
                    success = run()
                    result["attempts"][id]["retry"] = success
                    assert success["result"]["status"] == "success", (id, success)
                    if id == "3-7":
                        black, white = success["trials"]
                        assert black["workspace_hash"] == white["workspace_hash"] and black["workspace_hash"]
                        assert black["measurements"][0]["evidence"]["card_dark"]
                        assert not white["measurements"][0]["evidence"]["card_dark"]
                    shot(id + "-retry-clear")
                    print(id, "near miss and retry verified", flush=True)
                    if id != "3-7":
                        click("controls", "next")
                click("controls", "retry")
                click("controls", "exit")
                route("3-7")
                enter("3-7")
                assert page.evaluate("window.__ssokLearning.scene.source") == source, "Reopened mission must retain source"
                if args.locale_matrix:
                    for index, locale in enumerate(["ko", "zh_CN", "ja", "en"]):
                        page.reload(timeout=120000)
                        wait("() => window.__ssokRoute?.screen === 'title'")
                        if page.evaluate("window.__ssokRoute.locale") != locale:
                            route("language")
                            page.keyboard.press("Home")
                            for _ in range(index):
                                page.keyboard.press("ArrowDown")
                            page.keyboard.press("Enter")
                            wait("locale => window.__ssokRoute?.locale === locale", locale)
                        route("play")
                        route("world_2")
                        shot(locale + "-map")
                        for id in NEAR_MISSES:
                            route(id)
                            enter(id)
                            page.set_viewport_size({"width": 1152, "height": 648})
                            page.wait_for_timeout(350)
                            shot(f"{locale}-{id}-compact")
                            page.set_viewport_size({"width": args.width, "height": args.height})
                            page.wait_for_timeout(350)
                            click("controls", "exit")
                        print(locale, "localized map and compact stages captured", flush=True)
            except Exception as error:
                result["failure"] = str(error)
                shot("unexpected")
                raise
            finally:
                context.close()
                browser.close()
                result["browser_closed"] = not browser.is_connected()
    finally:
        server.shutdown()
        thread.join(timeout=5)
        server.server_close()
        result["server_closed"] = not thread.is_alive()
        (args.output / "result.json").write_text(json.dumps(result, indent=2, ensure_ascii=False), encoding="utf-8")
    if result["errors"]:
        raise SystemExit(result["errors"])


if __name__ == "__main__":
    main()
