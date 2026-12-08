#!/usr/bin/env python3
"""Verify Lab placement, a rejected snap, retry and a real project round-trip."""

from __future__ import annotations

import argparse
from functools import partial
from http.server import ThreadingHTTPServer
import json
from pathlib import Path
from threading import Thread

from playwright.sync_api import sync_playwright
from browser_authoring import READ_DOCUMENTS
from browser_smoke import Handler, capture_view


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--directory", type=Path, required=True)
    parser.add_argument("--layout", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    layout = json.loads(args.layout.read_text(encoding="utf-8"))
    server = ThreadingHTTPServer(("127.0.0.1", 0), partial(Handler, directory=str(args.directory.resolve())))
    thread = Thread(target=server.serve_forever, daemon=True)
    thread.start()
    url = f"http://127.0.0.1:{server.server_port}/?ssok_verify=1&ssok_workshop=0"
    result = {"port": server.server_port, "errors": []}
    title = "Browser attachment snapshot"
    try:
        with sync_playwright() as playwright:
            browser = playwright.chromium.launch(headless=True,
                args=["--enable-unsafe-swiftshader", "--use-gl=angle", "--use-angle=swiftshader"])
            context = browser.new_context(viewport=dict(zip(("width", "height"), layout["viewport"])), locale="en-US")
            page = context.new_page()
            page.on("pageerror", lambda error: result["errors"].append(str(error)))
            page.on("console", lambda message: result["errors"].append(message.text)
                    if message.type == "error" or message.text.startswith(("ERROR:", "SCRIPT ERROR:")) else None)

            def wait(expression, arg=None):
                return page.wait_for_function(expression, arg=arg, timeout=35000).json_value()

            def audit():
                return page.evaluate("window.__ssokCampaign")

            def target(group, key, scope="__ssokCampaign"):
                return wait("([s,g,k]) => window[s]?.[g]?.[k]?.length === 2 && window[s][g][k]", [scope, group, key])

            def click(position):
                page.mouse.click(*position)
                page.wait_for_timeout(500)

            def note(name):
                result[name] = audit()
                capture_view(page, args.output / f"{name}.png")

            def enter():
                wait("() => window.__ssokRoute?.screen === 'title'")
                click(target("points", "lab", "__ssokRoute"))
                wait("() => window.__ssokRoute?.screen === 'lab' && window.__ssokCampaign")

            def search(part):
                click(target("controls", "search"))
                page.keyboard.press("Control+A")
                page.keyboard.type(part)

            def feedback(expected):
                wait("title => window.__ssokCampaign?.feedback?.title === title", expected)

            try:
                page.goto(url, timeout=120000)
                enter()
                click(target("controls", "assembly"))
                search("plate 120")
                click(target("tray", "kit_plate_120_80"))
                floor = audit()["floor"]
                page.mouse.move(*floor)
                feedback("Floor placement preview")
                click(floor)
                wait("() => window.__ssokCampaign.part_count === 1 && !window.__ssokCampaign.held")
                assert audit()["link_count"] == 0
                note("loose")

                search("beam 60")
                click(target("tray", "kit_beam_60"))
                first = target("holes", "kit_plate_120_80/h2_front")
                page.mouse.move(*first)
                feedback("Attachment preview")
                click(first)
                feedback("Attached")
                first_links = audit()["link_count"]
                assert first_links > 0

                search("wheel 65")
                click(target("tray", "wheel_65"))
                second = target("holes", "kit_plate_120_80/h23_front")
                page.mouse.move(*second)
                feedback("Not attached")
                click(second)
                assert audit()["held"] and audit()["link_count"] == first_links and audit()["part_count"] == 2
                note("incompatible-rejection")
                page.keyboard.press("Escape")
                wait("() => !window.__ssokCampaign.held")
                search("beam 60")
                click(target("tray", "kit_beam_60"))
                page.mouse.move(*second)
                feedback("Attachment preview")
                click(second)
                feedback("Attached")
                final_links = audit()["link_count"]
                assert final_links > first_links and audit()["part_count"] == 3 and "Plate 120" in audit()["feedback"]["detail"]
                note("retry-confirmed")

                points = layout["points"]
                click(points["lab_projects"])
                click(points["lab_projects_mine_tab"])
                click(points["lab_project_name"])
                page.keyboard.press("Control+A")
                page.keyboard.type(title)
                click(points["lab_save"])
                docs = wait(f"async (title) => (await ({READ_DOCUMENTS})()).find(d => d.title === title)", title)
                assert len(docs["graph"]["links"]) == final_links
                note("saved")

                page.reload(timeout=120000)
                enter()
                assert audit()["part_count"] == 0
                click(points["lab_projects"])
                click(points["lab_projects_mine_tab"])
                click(points["lab_saved_first"])
                click(points["lab_open"])
                page.keyboard.press("Enter", delay=120)
                wait("n => window.__ssokCampaign.link_count === n && window.__ssokCampaign.part_count === 3", final_links)
                click(target("parts", "kit_beam_60"))
                feedback("Attached")
                assert "Plate 120" in audit()["feedback"]["detail"]
                note("restored-selection")
            except Exception:
                note("failure")
                raise
            finally:
                context.close()
                browser.close()
                result["browser_closed"] = not browser.is_connected()
    finally:
        server.shutdown()
        thread.join(timeout=5)
        server.server_close()
        result["listener_closed"] = not thread.is_alive() and server.socket.fileno() == -1
        (args.output / "result.json").write_text(json.dumps(result, indent=2) + "\n", encoding="utf-8")
    if result["errors"] or not result["listener_closed"] or not result["browser_closed"]:
        raise SystemExit(result["errors"])
    print("Lab incompatible part, retry, project save, reload and restored attachment verified.")


if __name__ == "__main__":
    main()
