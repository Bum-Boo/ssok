#!/usr/bin/env python3
"""Check browser persistence, project transfer and canvas authoring on the real export."""

from __future__ import annotations

import argparse
from functools import partial
from http.server import ThreadingHTTPServer
import json
from pathlib import Path
import threading
import time
import traceback

from playwright.sync_api import sync_playwright

from browser_smoke import Handler, capture_view, load_layout

READ_DOCUMENTS = """async () => {
    const documents = [];
    for (const info of await indexedDB.databases()) {
        const db = await new Promise((resolve, reject) => {
            const request = indexedDB.open(info.name);
            request.onsuccess = () => resolve(request.result);
            request.onerror = () => reject(request.error);
        });
        for (const name of Array.from(db.objectStoreNames)) {
            const store = db.transaction(name, 'readonly').objectStore(name);
            const read = request => new Promise((resolve, reject) => {
                request.onsuccess = () => resolve(request.result);
                request.onerror = () => reject(request.error);
            });
            const [keys, values] = await Promise.all([read(store.getAllKeys()), read(store.getAll())]);
            for (let i = 0; i < keys.length; i++) {
                if (String(keys[i]).includes('/projects/') && String(keys[i]).endsWith('.json')) {
                    documents.push(JSON.parse(new TextDecoder().decode(values[i].contents)));
                }
            }
        }
        db.close();
    }
    return documents;
}"""


def endpoints(link):
    return {(link["a_part"], link["a_port"]), (link["b_part"], link["b_port"])}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--directory", type=Path, default=Path("build/web"))
    parser.add_argument("--output", type=Path, default=Path("build/browser-authoring"))
    parser.add_argument("--executable")
    parser.add_argument("--url")
    parser.add_argument("--hardware", action="store_true", help="Use the local display and OpenGL for GPU verification")
    args = parser.parse_args()
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=True)
    server = None
    if not args.url:
        server = ThreadingHTTPServer(("127.0.0.1", 0), partial(Handler, directory=str(args.directory.resolve())))
        threading.Thread(target=server.serve_forever, daemon=True).start()
    base_url = args.url or f"http://127.0.0.1:{server.server_address[1]}/"
    # The app opens on menus; this gate exercises the workshop coordinates directly.
    url = base_url + ("&" if "?" in base_url else "?") + "ssok_workshop=1"
    logs, checks = [], []
    result = {"url": url, "passed": False, "checks": checks}

    def persist():
        (output / "result.json").write_text(json.dumps(result, indent=2) + "\n")
        (output / "console.json").write_text(json.dumps(logs, indent=2) + "\n")
        (output / "completed-checks.json").write_text(json.dumps(checks, indent=2) + "\n")

    def stage(message):
        result["stage"] = message
        print(message, flush=True)
        persist()

    persist()
    try:
        layout = load_layout(args.directory, output)
        with sync_playwright() as playwright:
            graphics = ["--enable-gpu", "--ignore-gpu-blocklist", "--use-gl=angle", "--use-angle=gl"] if args.hardware else ["--enable-unsafe-swiftshader", "--use-gl=angle", "--use-angle=swiftshader"]
            browser = playwright.chromium.launch(headless=not args.hardware, executable_path=args.executable, args=graphics)
            context = browser.new_context(viewport=dict(zip(("width", "height"), layout["viewport"])),
                locale="en-US", accept_downloads=True, permissions=["clipboard-read", "clipboard-write"])
            page = context.new_page()
            clipboard_page = context.new_page()
            clipboard_url = base_url.split("?")[0].rstrip("/") + "/__ssok_test_clipboard__"
            clipboard_page.route(clipboard_url, lambda route: route.fulfill(body="<p>Synthetic project transfer</p>"))
            clipboard_page.goto(clipboard_url)
            def record_console(message):
                logs.append({"type": message.type, "text": message.text})
                if message.text.startswith("SSOK_TEST_PASTE"):
                    print(message.text, flush=True)

            page.on("console", record_console)
            page.on("pageerror", lambda error: logs.append({"type": "error", "text": str(error)}))
            page.add_init_script("window.addEventListener('paste', event => console.log('SSOK_TEST_PASTE ' + event.clipboardData.getData('text').length))")

            def click(name):
                stage(f"Click {name}")
                page.mouse.click(*layout["points"][name])
                # Browser input acknowledgements precede Godot's next canvas/UI frame.
                page.evaluate("() => new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve)))")

            def ready():
                page.wait_for_function("!document.querySelector('#status')", timeout=120000)
                page.locator("canvas").wait_for(state="visible", timeout=120000)
                page.evaluate("() => new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve)))")
                stage("Workshop ready")

            def capture(name):
                stage(name)
                capture_view(page, output / (name + ".png"))

            def replace_text(name, value):
                stage(f"Paste {len(value)} characters into {name}")
                clipboard_page.bring_to_front()
                clipboard_page.evaluate("""value => Promise.race([
                    navigator.clipboard.writeText(value),
                    new Promise((_, reject) => setTimeout(() => reject(new Error('Clipboard write timed out')), 5000))
                ])""", value)
                stage(f"Clipboard contains {len(value)} characters")
                page.bring_to_front()
                click(name)
                page.keyboard.press("Control+A")
                page.wait_for_timeout(250)
                page.keyboard.press("Control+V")
                page.evaluate("() => new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve)))")
                stage(f"Paste dispatched to {name}")

            def choose_file_action(index):
                click("export")
                for _ in range(index + 1):
                    page.keyboard.press("ArrowDown")
                    page.evaluate("() => new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve)))")
                page.keyboard.press("Enter")
                page.wait_for_timeout(300)

            def export_document(name):
                click("projects_mine_tab")
                with page.expect_download(timeout=30000) as pending:
                    choose_file_action(0)
                download = pending.value
                path = output / (name + ".json")
                download.save_as(path)
                return json.loads(path.read_text())

            def wait_for_saved_project(title, evidence):
                deadline = time.monotonic() + 30
                while True:
                    documents = page.evaluate(READ_DOCUMENTS)
                    saved = next((doc for doc in documents if doc["title"] == title), None)
                    if saved is not None or time.monotonic() >= deadline:
                        break
                    page.wait_for_timeout(250)
                (output / evidence).write_text(json.dumps(documents, indent=2) + "\n")
                assert saved is not None, f"{title!r} was not persisted to IndexedDB"
                return saved

            try:
                page.goto(url, wait_until="networkidle", timeout=120000)
                page.bring_to_front()
                ready()
                click("starter")
                page.keyboard.press("ArrowDown")
                # In a slow software-rendered startup the menu can consume both keys in one
                # frame, before the first item is focused. Let Godot process the selection.
                page.evaluate("() => new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve)))")
                page.keyboard.press("Enter")
                page.wait_for_timeout(400)
                click("projects")
                click("projects_mine_tab")
                replace_text("project_name", "Browser saved arm")
                click("save")
                saved = wait_for_saved_project("Browser saved arm", "persisted-documents.json")
                assert {"shell_arm_base", "kit_servo_link_100", "kit_gripper_base"} <= {part["id"] for part in saved["graph"]["parts"]}, "The saved graph must be SSOK Arm"
                assert "Servo(" in saved["source"], "Learner code is missing from saved project"
                checks.append("Real user:// project persisted to browser IndexedDB")
                capture("01-saved")
                page.reload(wait_until="networkidle", timeout=120000)
                ready()
                assert page.evaluate(READ_DOCUMENTS)[0] == saved, "Project changed or disappeared after reload"
                click("projects")
                click("projects_mine_tab")
                click("saved_first")
                click("open")
                capture("02-replace-confirmation")
                # ConfirmationDialog focuses OK; Windows and Linux order its buttons differently.
                page.keyboard.press("Enter", delay=100)
                page.wait_for_timeout(300)
                capture("03-reopened")
                click("projects")
                reopened = export_document("reopened")
                assert reopened["title"] == saved["title"], "Open failed to restore the project title"
                assert reopened["graph"] == saved["graph"] and reopened["source"] == saved["source"], "Open failed to restore graph and source"
                checks.append("Reload, open confirmation and exported JSON preserve graph and learner code")
                capture("04-exported")
                transferred = dict(reopened, title="Browser imported arm")
                choose_file_action(2)
                replace_text("transfer_text", json.dumps(transferred))
                click("import")
                capture("05-import-confirmation")
                page.keyboard.press("Enter", delay=100)
                page.wait_for_timeout(300)
                click("projects")
                imported = export_document("after-valid-import")
                assert imported["title"] == transferred["title"], "Pasted JSON import failed to restore its distinct project title"
                assert imported["graph"] == saved["graph"] and imported["source"] == saved["source"], "Clipboard JSON import changed graph or source"
                checks.append("Actual clipboard paste, import confirmation and re-export preserve the shared project")
                choose_file_action(2)
                replace_text("transfer_text", '{"format":"ssok-project","version":999}')
                click("import")
                capture("06-invalid-import-rejected")
                unchanged = export_document("after-invalid-import")
                assert unchanged["title"] == imported["title"] and unchanged["graph"] == saved["graph"] and unchanged["source"] == saved["source"], "Invalid import changed current work"
                checks.append("Malformed/incompatible project import leaves the current project unchanged")
                click("close_projects")
                click("blocks_tab")
                capture("07-blocks")
                page.mouse.move(*layout["points"]["blocks_palette_thumb"])
                page.mouse.down()
                page.mouse.move(*layout["points"]["blocks_palette_target"], steps=10)
                page.mouse.up()
                page.evaluate("() => new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve)))")
                click("add_block")
                page.mouse.move(*layout["points"]["blocks_scroll"])
                page.mouse.wheel(0, 10000)
                page.wait_for_timeout(300)
                replace_text("block_seconds", "0.2")
                page.keyboard.press("Enter")
                page.wait_for_timeout(400)
                capture("09-blocks-applied")
                click("projects")
                edited = export_document("after-block-edit")
                assert edited["graph"] == saved["graph"], "Block edit changed assembly graph"
                assert edited["source"].startswith(saved["source"]) and edited["source"].endswith("sleep(0.2)"), "Added/edited sleep block was not applied to learner code"
                checks.append("Actual block addition, numeric editing and automatic apply preserve prior source and update exported code")
                click("close_projects")
                replace_text("block_seconds", "0.3")
                click("run_code")
                page.wait_for_timeout(400)
                click("projects")
                executed = export_document("after-pending-block-run")
                assert executed["graph"] == saved["graph"], "Running pending blocks changed the authored graph"
                assert executed["source"].endswith("sleep(0.3)"), "Run code did not apply the visible pending block value"
                checks.append("Run code applies pending blocks without requiring a separate Apply action")
                click("close_projects")
                click("run_mode")
                click("wiring_tab")
                capture("10-wiring-before")
                click("wire_disconnect_shoulder")
                click("wiring_alternate")
                # Wiring retains the previously selected unwired input (the sonar).
                # Choose the freed shoulder signal and then its new pin in the actual menus.
                for control, steps in (("wire_source", "source_steps"), ("wire_pin", "pin_steps")):
                    click(control)
                    for _ in range(layout["wire_choices"][steps]):
                        page.keyboard.press("ArrowDown")
                        page.evaluate("() => new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve)))")
                    page.keyboard.press("Enter")
                    page.evaluate("() => new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve)))")
                click("wire_connect")
                capture("11-wiring-after")
                click("projects")
                rewired = export_document("after-rewire")
                assert rewired["graph"]["parts"] == saved["graph"]["parts"], "Electrical rewiring moved or rotated an assembled part"
                old_links, new_links = saved["graph"]["links"], rewired["graph"]["links"]
                removed = [link for link in old_links if link not in new_links]
                added = [link for link in new_links if link not in old_links]
                assert len(removed) == len(added) == 1, "Rewiring must replace exactly one electrical connection"
                parts = saved["graph"]["parts"]
                board = next(i for i, part in enumerate(parts) if part["id"] == "kit_controller_compact")
                original = endpoints(removed[0])
                assert (board, "pin_3") in original, f"Disconnected the wrong board pin: {original}"
                (motor,) = original - {(board, "pin_3")}
                assert parts[motor[0]]["id"] == "kit_servo_desk" and motor[1] == "signal", f"Disconnected the wrong device: {motor}"
                assert endpoints(added[0]) == {motor, (board, "pin_8")}, f"Wrong reconnection for {motor}: {added[0]}"
                checks.append("Wiring controls move the selected motor signal to pin 8 while preserving every part transform")
                click("close_projects")
                page.keyboard.press("Control+z")
                # Keyboard acknowledgement can precede Godot's input frame.
                page.evaluate("() => new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve)))")
                click("projects")
                undone = export_document("after-wire-undo")
                disconnected = dict(saved["graph"], links=[link for link in old_links if link != removed[0]])
                assert undone["graph"] == disconnected, "Undo did not restore the exact disconnected graph"
                click("close_projects")
                page.keyboard.press("Control+Shift+z")
                page.evaluate("() => new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve)))")
                click("projects")
                redone = export_document("after-wire-redo")
                assert redone["graph"] == rewired["graph"], "Redo did not restore the chosen wire and original transforms"
                checks.append("Actual keyboard Undo/Redo restores electrical edits in the exported graph")
                # Export left Code · JSON selected; Save is on My robots.
                click("projects_mine_tab")
                click("save")
                snapshot = wait_for_saved_project(transferred["title"], "persisted-after-wire.json")
                assert snapshot["graph"] == rewired["graph"] and snapshot["source"] == executed["source"], "Saved rewire mismatch"
                page.reload(wait_until="networkidle", timeout=120000)
                ready()
                click("projects")
                click("projects_mine_tab")
                click("saved_first")
                click("open")
                page.keyboard.press("Enter", delay=100)
                page.evaluate("() => new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve)))")
                click("projects")
                restored = export_document("reopened-after-wire")
                assert restored["title"] == transferred["title"], "Opened the wrong saved snapshot"
                assert restored["graph"] == rewired["graph"] and restored["source"] == executed["source"], "Reopened project lost a wire, transform or code"
                checks.append("Saved rewiring and code survive a page reload and confirmed project reopen")
                click("close_projects")
                page.set_viewport_size({"width": 1152, "height": 577})
                capture("12-compact-workshop")
                checks.append("Rendered Blocks/Wiring tabs and compact 1152×577 workshop captured for review")
                errors = [entry for entry in logs if entry["type"] == "error" or entry["text"].startswith(("ERROR:", "SCRIPT ERROR:"))]
                assert not errors, f"Browser reported errors: {errors}"
                result.update(passed=True, errors=errors, browser=browser.version)
                print(f"Browser authoring checks passed: {output}")
            except BaseException as error:
                result["failure"] = f"{type(error).__name__}: {error}"
                persist()
                print(traceback.format_exc(), flush=True)
                try:
                    capture_view(page, output / "failure.png")
                except Exception:
                    pass  # A browser crash can prevent screenshots; preserve the original failure.
                raise
            finally:
                browser.close()
    except BaseException as error:
        result.setdefault("failure", f"{type(error).__name__}: {error}")
        raise
    finally:
        persist()
        if server:
            server.shutdown()
            server.server_close()


if __name__ == "__main__":
    main()
