#!/usr/bin/env python3
"""Confirm the Web title starts without its deferred packs and that routes wait for the ones they read."""

import argparse
import json
from pathlib import Path

from playwright.sync_api import sync_playwright

from browser_web_load import SWIFTSHADER, pages_server

DEFERRED = "**/{content,workshop}-*.pck"


def observe(page, errors):
    page.on("pageerror", lambda error: errors.append(str(error)))
    page.on("console", lambda message: errors.append(message.text) if message.type == "error" or
            message.text.startswith(("ERROR:", "SCRIPT ERROR:")) else None)


def check(browser, url, output):
    requests, errors, missions, held, holding = [], [], {}, [], [True]
    context = browser.new_context(locale="en-US", viewport={"width": 1400, "height": 950}, service_workers="block")
    page = context.new_page()
    page.on("request", lambda request: requests.append(request.url.rsplit("/", 1)[1].split("-")[0])
            if request.url.endswith(".pck") and "/index.pck" not in request.url else None)
    observe(page, errors)

    def wait(expression, arg=None):
        return page.wait_for_function(expression, arg=arg, timeout=45000).json_value()

    def click(scope, group, key):
        point = wait("([scope, group, key]) => { const p = window[scope]?.[group]?.[key]; "
                     "return p?.length === 2 && p; }", [scope, group, key])
        page.mouse.click(*point)

    try:
        # Hold the deferred packs: the title, its language picker and Settings need none of them.
        page.route(DEFERRED, lambda route: held.append(route) if holding[0] else route.continue_())
        page.goto(url + "?ssok_verify=1&ssok_workshop=0", timeout=90000)
        wait("() => window.__ssokRoute?.screen === 'title' && !document.getElementById('status')")
        page.screenshot(path=output / "title.png")
        assert not errors, errors[:10]
        click("__ssokRoute", "points", "play")
        wait("() => window.__ssokRoute?.screen === 'loading'")
        assert requests == ["content"], requests
        holding[0] = False
        for route in held:
            route.continue_()
        for world, mission in enumerate(("1-1", "2-1", "3-1")):
            click("__ssokRoute", "points", f"world_{world}")
            click("__ssokRoute", "points", mission)
            observed = wait("id => { const m = window.__ssokCampaign; "
                            "return window.__ssokRoute?.screen === 'stage' && m?.id === id && "
                            "m.controls.exit.length === 2 && m; }", mission)
            assert observed["part_count"] > 0 and observed["result"]["status"] == "idle", observed
            missions[mission] = {"parts": observed["part_count"], "links": observed["link_count"], "returned": False}
            page.screenshot(path=output / f"{mission}.png")
            click("__ssokCampaign", "controls", "exit")
            wait("() => window.__ssokRoute?.screen === 'stages'")
            missions[mission]["returned"] = True
        assert requests == ["content", "workshop"], requests
        assert not errors, errors[:10]
    finally:
        context.close()
        (output / "result.json").write_text(json.dumps({"missions": missions, "requests": requests,
                                                       "errors": errors}, indent=2) + "\n", encoding="utf-8")


def check_recovery(browser, url, output):
    cases = (("en-US", "en", "content"), ("ko-KR", "ko", "workshop"), ("zh-CN", "zh_CN", "content"),
             ("ja-JP", "ja", "workshop"))
    for locale, expected, broken in cases:
        context = browser.new_context(locale=locale, viewport={"width": 520, "height": 720}, service_workers="block")
        page = context.new_page()
        errors, failing = [], [True]
        observe(page, errors)

        def screen(name):
            return page.wait_for_function("name => window.__ssokRoute?.screen === name && window.__ssokRoute",
                                          arg=name, timeout=45000).json_value()

        def point(name):
            return page.wait_for_function("name => { const p = window.__ssokRoute?.points[name]; "
                                          "return p?.length === 2 && p; }", arg=name, timeout=45000).json_value()

        try:
            page.route(f"**/{broken}-*.pck", lambda route: route.fulfill(status=200, body=b"truncated")
                       if failing[0] else route.continue_())
            page.goto(url + "?ssok_verify=1&ssok_workshop=0", timeout=90000)
            title = screen("title")
            assert title["locale"] == expected, title
            page.mouse.click(*title["points"]["play"])
            if broken == "workshop":
                # The stage list reads the content pack only; a mission needs the geometry.
                page.mouse.click(*point("world_0"))
                page.mouse.click(*point("1-1"))
            back = point("back")
            page.screenshot(path=output / f"recovery-{expected}.png")
            failing[0] = False
            page.mouse.click(*back)
            if broken == "workshop":
                screen("stages")
                page.mouse.click(*point("world_0"))
                page.mouse.click(*point("1-1"))
                page.wait_for_function("() => window.__ssokRoute?.screen === 'stage' && "
                                       "window.__ssokCampaign?.controls.exit.length === 2", timeout=45000)
            else:
                page.mouse.click(*screen("title")["points"]["play"])
                screen("stages")
            page.screenshot(path=output / f"after-recovery-{expected}.png")
            assert not errors, errors
        finally:
            context.close()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--directory", type=Path, default=Path("build/web"))
    parser.add_argument("--output", type=Path, default=Path("build/browser-workshop-pack"))
    parser.add_argument("--executable")
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    with pages_server(args.directory) as url, sync_playwright() as playwright:
        browser = playwright.chromium.launch(headless=True, executable_path=args.executable, args=SWIFTSHADER)
        try:
            check(browser, url, args.output)
            check_recovery(browser, url, args.output)
        finally:
            browser.close()
    print("Deferred packs: title without them, three mission round trips, one request per pack, "
          f"four recoveries, zero errors ({args.output})")


if __name__ == "__main__":
    main()
