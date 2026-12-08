#!/usr/bin/env python3
"""Drive the exported campaign with Chromium pointer/keyboard and read-only evidence."""

from __future__ import annotations

import argparse
from functools import partial
from http.server import ThreadingHTTPServer
import json
from pathlib import Path
import threading

from playwright.sync_api import sync_playwright
from browser_smoke import Handler, capture_view


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--directory", type=Path, default=Path("build/campaign-web"))
    parser.add_argument("--output", type=Path, default=Path("build/browser-campaign"))
    parser.add_argument("--executable")
    parser.add_argument("--middle", default="2-1")
    parser.add_argument("--high", default="3-3")
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    server = ThreadingHTTPServer(("127.0.0.1", 0), partial(Handler, directory=str(args.directory.resolve())))
    thread = threading.Thread(target=server.serve_forever, daemon=True)
    thread.start()
    console, attempts = [], {}
    browser_closed = False
    try:
        with sync_playwright() as playwright:
            browser = playwright.chromium.launch(headless=True, executable_path=args.executable,
                args=["--enable-unsafe-swiftshader", "--use-gl=angle", "--use-angle=swiftshader"])
            page = browser.new_page(viewport={"width": 1400, "height": 950}, locale="en-US")
            page.on("pageerror", lambda error: console.append({"type": "pageerror", "text": str(error)}))
            page.on("console", lambda message: console.append({"type": message.type, "text": message.text}))
            page.goto(f"http://127.0.0.1:{server.server_port}/?ssok_verify=1&ssok_workshop=0", timeout=120000)

            def wait(expr, arg=None, timeout=40000):
                return page.wait_for_function(expr, arg=arg, timeout=timeout).json_value()

            def audit():
                return page.evaluate("window.__ssokCampaign")

            def coords(section, key, scope="__ssokCampaign"):
                return wait("([scope, section, key]) => window[scope]?.[section]?.[key]?.length === 2 "
                            "&& window[scope][section][key]", [scope, section, key])

            def click(section, key, scope="__ssokCampaign"):
                page.mouse.click(*coords(section, key, scope))
                page.wait_for_timeout(500)

            def route(name):
                click("points", name, "__ssokRoute")

            def shot(name):
                capture_view(page, args.output / f"{name}.png")

            def stage(id):
                wait("id => window.__ssokCampaign?.id === id", id)

            def play(id):
                click("controls", "run")
                wait("() => ['success', 'not_met', 'indeterminate'].includes(window.__ssokCampaign?.result?.status) "
                     "&& window.__ssokCampaign.controls.retry.length === 2", timeout=110000)
                attempts[id] = audit()
                assert attempts[id]["result"]["status"] == "success" and attempts[id]["cleared"], f"{id} observed {attempts[id]['result']}"
                shot(id + "-clear")

            def load_solution(id):
                click("controls", "menu")
                page.keyboard.press("ArrowDown")
                page.keyboard.press("Enter")
                click("controls", "confirm")
                stage(id)

            try:
                route("play")
                route("world_0")
                shot("elementary-map")
                route("1-1")
                stage("1-1")
                assert audit()["result"]["status"] == "idle", "Stage entry must not execute"
                play("1-1")
                click("controls", "next")
                stage("1-2")
                click("controls", "assembly")
                click("tray", "kit_gripper_base")
                hole = coords("holes", "kit_servo_link_100/tip_b_front")
                wrong = coords("holes", "kit_servo_link_100/horn_a")
                page.mouse.move(*wrong)
                wait("() => window.__ssokCampaign?.feedback?.title === 'Not attached'", timeout=9000)
                blocked = audit()
                page.mouse.click(*wrong)
                wait("() => window.__ssokCampaign?.held", timeout=2500)
                assert audit()["link_count"] == blocked["link_count"]
                attempts["stage_rejected"] = audit()
                shot("1-2-snap-rejected")
                page.mouse.move(*hole)
                wait("() => window.__ssokCampaign?.feedback?.title === 'Attachment preview'", timeout=9000)
                preview = audit()
                shot("1-2-snap-preview")
                page.mouse.click(*hole)
                wait("() => window.__ssokCampaign?.feedback?.title === 'Attached'", timeout=9000)
                attached = audit()
                assert attached["link_count"] > preview["link_count"] and attached["feedback"]["detail"]
                shot("1-2-snap-confirmed")
                click("controls", "exit")
                route("1-2")
                stage("1-2")
                assert audit()["link_count"] == attached["link_count"], "Reentry must restore attachment"
                click("parts", "kit_gripper_base")
                wait("() => window.__ssokCampaign?.feedback?.title === 'Attached'", timeout=9000)
                shot("1-2-restored-selection")
                play("1-2")
                click("controls", "exit")
            except Exception as error:
                attempts["elementary_ui_error"] = str(error)
                shot("elementary-failure")
            for world, id in [(1, args.middle), (2, args.high)]:
                try:
                    page.reload(timeout=100000)
                    wait("() => window.__ssokRoute?.screen === 'title'")
                    route("play")
                    route(f"world_{world}")
                    shot(f"world-{world + 1}-map")
                    route(id)
                    stage(id)
                    load_solution(id)
                    play(id)
                except Exception as error:
                    attempts[f"{id}_ui_error"] = str(error)
                    shot(f"{id}-failure")
            try:
                page.reload(timeout=100000)
                wait("() => window.__ssokRoute?.screen === 'title'")
                route("play")
                shot("classic-map")
                route("light-on")
                stage("light-on")
                assert not audit()["cleared"], "An observatory clear must not clear the Classic LED stage"
                load_solution("light-on")
                play("light-on")
            except Exception as error:
                attempts["classic_ui_error"] = str(error)
                shot("classic-failure")
            try:
                page.reload(timeout=100000)
                wait("() => window.__ssokRoute?.screen === 'title'")
                route("lab")
                wait("() => window.__ssokRoute?.screen === 'lab' && window.__ssokCampaign")
                click("controls", "assembly")

                def tray_search(query):
                    click("controls", "search")
                    page.keyboard.press("Control+a")
                    page.keyboard.type(query)
                    page.wait_for_timeout(350)

                tray_search("plate 120")
                click("tray", "kit_plate_120_80")
                floor = audit()["floor"]
                page.mouse.move(*floor)
                wait("() => window.__ssokCampaign?.feedback?.title === 'Floor placement preview'", timeout=6000)
                shot("lab-floor-preview")
                page.mouse.click(*floor)
                wait("() => window.__ssokCampaign?.part_count === 1 && !window.__ssokCampaign?.held", timeout=6000)
                assert audit()["link_count"] == 0
                attempts["lab_loose"] = audit()
                shot("lab-loose")
                tray_search("beam 60")
                tray = coords("tray", "kit_beam_60")
                hole = coords("holes", "kit_plate_120_80/h2_front")
                page.mouse.move(*tray)
                page.mouse.down()
                page.mouse.move(*hole, steps=20)
                wait("() => window.__ssokCampaign?.feedback?.title === 'Attachment preview'", timeout=6000)
                shot("lab-snap-preview")
                page.mouse.up()
                wait("() => window.__ssokCampaign?.feedback?.title === 'Attached'", timeout=6000)
                assert audit()["link_count"] >= 1
                attempts["lab_attached"] = audit()
                shot("lab-snap-confirmed")
            except Exception as error:
                attempts["lab_ui_error"] = str(error)
                page.mouse.up()
                shot("lab-failure")
            browser.close()
            browser_closed = not browser.is_connected()
    finally:
        server.shutdown()
        thread.join(timeout=5)
        server.server_close()
        errors = [entry for entry in console if entry["type"] in {"error", "pageerror"} or
                  entry["text"].startswith(("ERROR:", "SCRIPT ERROR:"))]
        receipt = {"attempts": attempts, "errors": errors, "port": server.server_port,
                   "listener_closed": server.socket.fileno() == -1 and not thread.is_alive(),
                   "browser_closed": browser_closed}
        (args.output / "result.json").write_text(json.dumps(receipt, indent=2), encoding="utf-8")
        print(json.dumps({"observed": list(attempts), "console_errors": errors}, ensure_ascii=False))
    if errors or any(key.endswith("_ui_error") for key in attempts):
        raise SystemExit(1)


if __name__ == "__main__":
    main()
