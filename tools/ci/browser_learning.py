#!/usr/bin/env python3
"""Exercise Stage solutions and interrupt a loop through actual Web canvas controls."""
from __future__ import annotations

import argparse
from functools import partial
from http.server import ThreadingHTTPServer
import json
from pathlib import Path
import struct
import threading

from playwright.sync_api import sync_playwright
from browser_smoke import Handler, capture_view, load_layout


# Each pair is the part supplying power and the part receiving it. Drive channels
# ending at a TT motor's "power" port are already wired in the starter Rover.
BOARD_POWER = ("battery_holder_4aa", "microbit")
CAR_POWER = [("battery_holder_4aa", "motor_driver"), ("motor_driver", "microbit")]
SENSOR_CAR_POWER = [*CAR_POWER, ("microbit", "hc_sr04")]
COURSE = {
    "light-on": (["led_lit"], [BOARD_POWER]),
    "finish-line": (["min_x"], CAR_POWER),
    "raise-flag": (["max_height"], [BOARD_POWER, ("microbit", "kit_servo_desk")]),
    "wall-brake": (["wall_distance", "robot_speed", "wall_contact"], SENSOR_CAR_POWER),
    "first-robot": (["min_x"], SENSOR_CAR_POWER),
}


def power_connections(graph):
    connections = []
    for link in graph.get("links", []):
        for supply, load in (("a", "b"), ("b", "a")):
            if link[f"{load}_port"] == "power_in":
                assert link[f"{supply}_port"].startswith("power_out"), link
                parts = graph["parts"]
                connections.append((parts[link[f"{supply}_part"]]["id"], parts[link[f"{load}_part"]]["id"]))
    return connections


def assert_same_graph(exported, observed):
    assert exported["version"] == observed["version"] and exported["links"] == observed["links"], "Wrong challenge wiring"
    # The observer and the download use different JSON decimal precision. Compare
    # the exact 12 single-precision transform components that Godot loads.
    for actual, expected in zip(exported["parts"], observed["parts"], strict=True):
        assert actual["id"] == expected["id"], (actual["id"], expected["id"])
        assert struct.pack("!12f", *actual["transform"]) == struct.pack("!12f", *expected["transform"]), actual["id"]


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--directory", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--executable")
    parser.add_argument("--hardware", action="store_true", help="Use the local display and OpenGL for GPU verification")
    args = parser.parse_args()
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=True)
    layout = load_layout(args.directory, output)
    server = ThreadingHTTPServer(("127.0.0.1", 0), partial(Handler, directory=str(args.directory.resolve())))
    threading.Thread(target=server.serve_forever, daemon=True).start()
    base_url = f"http://127.0.0.1:{server.server_address[1]}/"
    url = base_url + "?ssok_verify=1&ssok_workshop=0"
    result = {"passed": False, "checks": [], "stages": [], "url": url}
    console = []

    def persist():
        (output / "result.json").write_text(json.dumps(result, indent=2) + "\n")
        (output / "console.json").write_text(json.dumps(console, indent=2) + "\n")

    try:
        with sync_playwright() as playwright:
            graphics = ["--enable-gpu", "--ignore-gpu-blocklist", "--use-gl=angle", "--use-angle=gl"] if args.hardware else ["--enable-unsafe-swiftshader", "--use-gl=angle", "--use-angle=swiftshader"]
            browser = playwright.chromium.launch(headless=not args.hardware, executable_path=args.executable, args=graphics)
            context = browser.new_context(viewport=dict(zip(("width", "height"), layout["viewport"])),
                permissions=["clipboard-read", "clipboard-write"], locale="en-US", accept_downloads=True)
            page = context.new_page()
            clipboard = context.new_page()
            clipboard.route("**/__clipboard__", lambda route: route.fulfill(body="Synthetic learner code"))
            clipboard.goto(url.split("?")[0] + "__clipboard__")
            page.on("console", lambda message: console.append({"type": message.type, "text": message.text}))
            page.on("pageerror", lambda error: console.append({"type": "error", "text": str(error)}))

            def click(name):
                if name in {"stages_tab", "code_tab"}:
                    direction = "tabs_scroll_right" if name == "stages_tab" else "tabs_scroll_left"
                    for _ in range(layout["program_tab_count"]):
                        page.mouse.click(*layout["points"][direction], delay=50)
                        page.wait_for_timeout(100)
                    name += "_scrolled"
                page.mouse.click(*layout["points"][name], delay=100)
                page.wait_for_timeout(700)

            def press(key):
                page.keyboard.press(key, delay=100)
                page.evaluate("() => new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve)))")

            def wait_for_clear(stage_id, metrics):
                # Stop on a terminal failure as well, so its real measurements reach the report.
                page.wait_for_function("""id => {
                    const result = window.__ssokLearning?.result;
                    return result?.stage_id === id &&
                        ['success', 'not_met', 'indeterminate', 'cancelled'].includes(result.stage.status);
                }""", arg=stage_id, timeout=120000)
                observation = page.evaluate("window.__ssokLearning")
                stage = observation["result"]["stage"]
                assert stage["success"], (stage_id, stage)
                assert [rule["metric"] for rule in stage["measurements"]] == metrics, (stage_id, stage)
                assert all(rule["met"] for rule in stage["measurements"]), (stage_id, stage)
                return observation

            try:
                print("Loading Web export", flush=True)
                page.goto(url, wait_until="networkidle", timeout=120000)
                page.bring_to_front()
                page.wait_for_function("!document.querySelector('#status')", timeout=120000)
                result["browser"] = browser.version
                result["renderer"] = page.evaluate("""() => {
                    const gl = document.querySelector('canvas').getContext('webgl2');
                    const debug = gl.getExtension('WEBGL_debug_renderer_info');
                    return debug ? gl.getParameter(debug.UNMASKED_RENDERER_WEBGL) : gl.getParameter(gl.RENDERER);
                }""")
                click("game_title_play")
                click("game_stage_light-on")
                for stage_id, (metrics, expected_power) in COURSE.items():
                    print(f"Starting Web course stage {stage_id}", flush=True)
                    page.wait_for_function("id => window.__ssokLearning?.result.stage_id === id", arg=stage_id)
                    start = page.evaluate("window.__ssokLearning.scene")
                    graph = start["graph"]
                    expected = layout["course_builds"][stage_id]
                    assert start["source"] == expected["starter_code"], f"{stage_id}: wrong starter program"
                    if stage_id == "first-robot":
                        assert not graph.get("parts") and not graph.get("links") and not start["source"], (stage_id, start)
                    else:
                        part_ids = [part["id"] for part in graph["parts"]]
                        assert "battery_holder_4aa" in part_ids and "microbit" in part_ids and start["source"], (stage_id, start)
                        assert graph["links"] and not power_connections(graph), (stage_id, graph)
                    capture_view(page, output / f"{stage_id}-start.png")
                    if stage_id == "light-on":
                        click("game_run_light-on")
                        page.wait_for_function("window.__ssokLearning.scene.run_mode")
                        unpowered = page.evaluate("window.__ssokLearning.result")
                        assert not unpowered["running"] and unpowered["stage"]["status"] == "idle", unpowered
                        click("game_stop_light-on")
                        page.wait_for_function("!window.__ssokLearning.scene.run_mode")
                        result["checks"].append("Disconnected battery prevents the LED program from starting")
                    if stage_id in ("light-on", "finish-line", "raise-flag"):
                        click("game_hint_" + stage_id)
                        click("game_hint_load_" + stage_id)
                    else:
                        click("game_solution_" + stage_id)
                        press("ArrowDown")
                        press("Enter")
                        # OK has keyboard focus, regardless of the platform's dialog button order.
                        press("Enter")
                    page.wait_for_function("""() => window.__ssokLearning.scene.graph.links?.some(
                        link => [link.a_port, link.b_port].includes('power_in'))""")
                    answer = page.evaluate("window.__ssokLearning.scene")
                    assert answer["source"] == layout["native_solutions"][stage_id], (stage_id, answer)
                    assert [part["id"] for part in answer["graph"]["parts"]] == expected["answer_parts"], f"{stage_id}: wrong answer kit"
                    assert sorted(power_connections(answer["graph"])) == sorted(expected_power), (stage_id, answer)
                    if stage_id != "first-robot":
                        removed = set(expected["assemble_indices"])
                        answer_parts = answer["graph"]["parts"]
                        assert [answer_parts[i]["id"] for i in sorted(removed)] == expected["assemble_parts"]
                        kept = [i for i in range(len(answer_parts)) if i not in removed]
                        assert graph["parts"] == [answer_parts[i] for i in kept], f"{stage_id}: wrong practice parts or transforms"
                        live = {answer_index: i for i, answer_index in enumerate(kept)}
                        retained = [
                            dict(link, a_part=live[link["a_part"]], b_part=live[link["b_part"]])
                            for link in answer["graph"]["links"]
                            if link["a_part"] in live and link["b_part"] in live
                            and "power_in" not in (link["a_port"], link["b_port"])
                        ]
                        assert graph["links"] == retained, f"{stage_id}: wrong practice mechanical or signal links"
                    click("game_run_" + stage_id)
                    observation = wait_for_clear(stage_id, metrics)
                    result["stages"].append({"name": stage_id, "start": start, "observation": observation})
                    result["checks"].append(f"{stage_id}: starter, powered answer and actual Web physics")
                    persist()
                    capture_view(page, output / f"{stage_id}-success.png")
                    print(f"PASS Web {stage_id}: {observation['result']['stage']}", flush=True)
                    if stage_id != "first-robot":
                        # The cleared result card focuses Next stage.
                        press("Enter")

                # Portable challenges retain their own scene (including the wall).
                # Exercise that separate authoring panel and its run-bound export proof.
                page.goto(base_url + "?ssok_verify=1", wait_until="networkidle", timeout=120000)
                page.wait_for_function("window.__ssokLearning !== undefined", timeout=120000)
                click("stages_tab")
                click("stage_picker")
                for _ in range(layout["challenge_ids"].index("wall-brake") + 1):
                    press("ArrowDown")
                press("Enter")
                click("stage_answer")
                page.wait_for_function("window.__ssokLearning.result.stage_id === 'wall-brake'")
                challenge_scene = page.evaluate("window.__ssokLearning.scene")
                assert "stage_wall" in [part["id"] for part in challenge_scene["graph"]["parts"]], challenge_scene
                click("run_code")
                wait_for_clear("wall-brake", COURSE["wall-brake"][0])
                click("stages_tab")
                page.mouse.move(*layout["points"]["stage_picker"])
                page.mouse.wheel(0, 3000)
                page.wait_for_timeout(1000)
                with page.expect_download(timeout=30000) as pending:
                    click("stage_export")
                challenge_path = output / "verified-challenge.json"
                pending.value.save_as(challenge_path)
                challenge = json.loads(challenge_path.read_text())
                assert challenge["format"] == "ssok-stage" and challenge["id"] == "wall-brake", challenge
                solution = challenge["author_solution"]
                assert_same_graph(challenge["scene"]["graph"], challenge_scene["graph"])
                assert_same_graph(solution["graph"], challenge_scene["graph"])
                assert solution["source"] == challenge_scene["source"] and solution["source"], "Wrong challenge code"
                assert [rule["metric"] for rule in challenge["rules"]] == COURSE["wall-brake"][0]
                result["checks"].append("Verified Web challenge downloads as a portable JSON file")
                persist()
                click("stop")
                click("code_tab")
                source = "while True:\n    pass\n"
                clipboard.bring_to_front()
                clipboard.evaluate("text => navigator.clipboard.writeText(text)", source)
                page.bring_to_front()
                click("code_editor")
                page.keyboard.press("Control+A", delay=100)
                page.wait_for_timeout(250)
                page.keyboard.press("Control+V", delay=100)
                page.wait_for_function("expected => window.__ssokLearning.scene.source === expected", arg=source, timeout=30000)
                click("run_code")
                page.wait_for_function("window.__ssokLearning.result.running === true")
                page.wait_for_timeout(1500)
                assert page.evaluate("window.__ssokLearning.result.running"), "Loop unexpectedly finished"
                click("stop")
                page.wait_for_function("window.__ssokLearning.result.state === 'stopped'")
                result["checks"].append("Infinite Web loop yields; UI Stop interrupts it")
                capture_view(page, output / "loop-stopped.png")
                errors = [entry for entry in console if entry["type"] == "error" or entry["text"].startswith(("ERROR:", "SCRIPT ERROR:"))]
                assert not errors, errors
                result["passed"] = True
            except BaseException as error:
                result["failure"] = str(error)
                try:
                    result["last_observation"] = page.evaluate("window.__ssokLearning")
                    capture_view(page, output / "failure.png")
                except Exception as capture_error:
                    result["capture_error"] = str(capture_error)
                raise
            finally:
                browser.close()
    finally:
        persist()
        server.shutdown()
        server.server_close()


if __name__ == "__main__":
    main()
