#!/usr/bin/env python3
"""Export, inspect and package Web, Linux, Windows and macOS artifacts."""

from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import zipfile

PROJECT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(PROJECT))
from tools.ci.install_godot import BUILD, VERSION, digest
from tools.ci.install_nsis import install as install_nsis
from tools.ci.desktop_package import audit_macos, audit_windows, build_installer, extract_macos, package_zip
from tools.ci.stage_identity import write_identity
from tools.ci.web_workshop_pack import split_web_pack

# Files reached from the bundled documentation, kept outside the application pack.
DOCUMENTATION_REFERENCES = (
    "CLAUDE-REVIEW.md",
    "assets/kenney/SOURCE.json",
    "assets/construction_kit/catalog.json",
    "CONTRIBUTING.md",
    "presets/arm.gd",
    "presets/claw_crane.gd",
    "presets/dash.gd",
    "presets/preset_build.gd",
    "presets/pup.gd",
    "presets/robot_lineup.gd",
    "presets/robot_showcase.gd",
    "presets/rover.gd",
    "presets/beginner_builds.gd",
    "presets/biped.gd",
    "presets/biped_gait.gd",
    "presets/construction_kit_humanoid.gd",
    "presets/humanoid.gd",
    "presets/humanoid_motion.gd",
    "presets/modular_humanoid.gd",
    "presets/yaw_biped.gd",
    "scenes/app.gd",
    "scenes/main.gd",
    "src/assembly/assembly_mode.gd",
    "src/assembly/part_node.gd",
    "src/assembly/port_indicators.gd",
    "src/assembly/port_wire_controller.gd",
    "src/assembly/transform_gizmo.gd",
    "src/assembly/wire_visuals.gd",
    "src/blocks/servo_program.gd",
    "src/core/app_controller.gd",
    "src/core/board_profile.gd",
    "src/core/campaign_course.gd",
    "src/core/campaign_field.gd",
    "src/core/campaign_missions.gd",
    "src/core/campaign_recipes.gd",
    "src/core/connection_graph.gd",
    "src/core/field_mission_recipes.gd",
    "src/core/field_mission_scenery.gd",
    "src/core/final_mission_builds.gd",
    "src/core/final_mission_field.gd",
    "src/core/gallery_field.gd",
    "src/core/gallery_missions.gd",
    "src/core/part_def.gd",
    "src/core/part_names.gd",
    "src/core/part_tray.gd",
    "src/core/port.gd",
    "src/core/project_store.gd",
    "src/core/stage_catalog.gd",
    "src/core/stage_definition.gd",
    "src/core/stage_level.gd",
    "src/core/stage_levels.gd",
    "src/core/stage_progress.gd",
    "src/core/stage_tutorials.gd",
    "src/library/library_config.gd",
    "src/library/library_rules.gd",
    "src/library/library_session.gd",
    "src/library/library_thumbnail.gd",
    "src/library/robot_tags.gd",
    "src/library/share_code.gd",
    "src/library/supabase_library.gd",
    "src/profiles/learner_program.gd",
    "src/screens/loading_screen.gd",
    "src/screens/menu_screen.gd",
    "src/screens/stage_select_screen.gd",
    "src/screens/title_screen.gd",
    "src/runtime/bundled_biped_motion.gd",
    "src/runtime/agent_camera_loop.gd",
    "src/runtime/agent_desktop_bridge.gd",
    "src/runtime/agent_goal_inbox.gd",
    "src/runtime/campaign_observation.gd",
    "src/runtime/drive_motor.gd",
    "src/runtime/line_sensor.gd",
    "src/runtime/led_device.gd",
    "src/runtime/gear_constraint.gd",
    "src/runtime/contact_button.gd",
    "src/runtime/contact_gripper.gd",
    "src/runtime/field_mission_observation.gd",
    "src/runtime/final_mission_observation.gd",
    "src/runtime/gallery_observation.gd",
    "src/runtime/kit_humanoid_motion.gd",
    "src/runtime/learned_biped_motion.gd",
    "src/runtime/manual_controller.gd",
    "src/runtime/mini_runtime.gd",
    "src/runtime/motion_lab_client.gd",
    "src/runtime/motion_policy.gd",
    "src/runtime/motion_snapshot.gd",
    "src/runtime/motion_trial.gd",
    "src/runtime/pickup_policy.gd",
    "src/runtime/pickup_scenario_store.gd",
    "src/runtime/pickup_trial.gd",
    "src/runtime/power_net.gd",
    "src/runtime/quadruped_gait.gd",
    "src/runtime/robot_motion_program.gd",
    "src/runtime/robot_topology.gd",
    "src/runtime/run_mode.gd",
    "src/runtime/servo_drive.gd",
    "src/runtime/sonar_beam.gd",
    "src/runtime/sonar_sensor.gd",
    "src/runtime/stage_evaluator.gd",
    "src/runtime/wiring.gd",
    "src/ui/blender_camera.gd",
    "src/ui/agent_trace_panel.gd",
    "src/ui/attachment_feedback.gd",
    "src/ui/block_program_panel.gd",
    "src/ui/browser_evidence.gd",
    "src/ui/browser_route_evidence.gd",
    "src/ui/camera_pad.gd",
    "src/ui/fly_camera.gd",
    "src/ui/interface_preferences.gd",
    "src/ui/library_browser.gd",
    "src/ui/library_upload_dialog.gd",
    "src/ui/motion_lab_panel.gd",
    "src/ui/part_card.gd",
    "src/ui/pickup_lab_panel.gd",
    "src/ui/placement_toolbar.gd",
    "src/ui/project_panel.gd",
    "src/ui/settings_panel.gd",
    "src/ui/ssok_locale.gd",
    "src/ui/ssok_theme.gd",
    "src/ui/kit/README.md",
    "src/ui/kit/kit.gd",
    "src/ui/kit/kit_button.gd",
    "src/ui/kit/kit_card.gd",
    "src/ui/kit/kit_card_grid.gd",
    "src/ui/kit/kit_confirm.gd",
    "src/screens/library_screen.gd",
    "src/ui/kit/kit_drawer.gd",
    "src/ui/kit/kit_empty_state.gd",
    "src/ui/kit/kit_list_row.gd",
    "src/ui/kit/kit_modal.gd",
    "src/ui/kit/kit_number.gd",
    "src/ui/kit/kit_part_tile.gd",
    "src/ui/kit/kit_project_file.gd",
    "src/ui/kit/kit_segmented.gd",
    "src/ui/kit/kit_select.gd",
    "src/ui/kit/kit_stage_overview.gd",
    "src/ui/kit/kit_stepper.gd",
    "src/ui/kit/kit_toast.gd",
    "src/ui/kit/ssok_theme_builder.gd",
    "src/ui/kit/ssok_tokens.gd",
    "src/ui/kit/ssok_type.gd",
    "src/ui/stage_goal_display.gd",
    "src/ui/workbench_surface.gd",
    "src/ui/workshop_framing.gd",
    "src/ui/workshop_guide.gd",
    "src/ui/guide_highlight.gd",
    "src/ui/stage_coach.gd",
    "src/ui/stage_hud.gd",
    "src/ui/stage_panel.gd",
    "src/ui/tutorial_panel.gd",
    "src/ui/web_clipboard.gd",
    "src/ui/wiring_panel.gd",
    "src/ui/workshop_look.gd",
    "src/ui/workshop_materials.gd",
    "tests/control_flow_check.gd",
    "tests/robot_lineup_presets_check.gd",
    "tests/lineup_refit_check.gd",
    "tests/core_authoring_check.gd",
    "tests/project_store_check.gd",
    "tests/parts_pack_gears_check.gd",
    "tests/parts_pack_environment_check.gd",
    "tools/docs/render_diagrams.py",
    "tools/localization/attachment_feedback_messages.json",
    "tools/blender/README.md",
    "tools/blender/lineup_meshes.py",
    "tools/godot/hardware_meshes.gd",
    "tools/godot/make_functional_parts.gd",
    "tools/godot/make_hardware_meshes.gd",
    "tools/godot/make_levels.gd",
    "AGENTS.md",
    "assets/fonts/README.md",
    "assets/fonts/OFL.txt",
    "assets/fonts/Pretendard-OFL.txt",
    "assets/fonts/JetBrainsMono-OFL.txt",
    "assets/materials/README.md",
    "assets/modular_humanoid/README.md",
    "presets/biped_motion.gd",
    "tests/biped_motion_check.gd",
    "tools/motion_lab/MCP.md",
    "tools/app_control/OPERATOR.md",
    "tools/motion_lab/PICKUP.md",
    "tools/rl_lab/reference/biped_mujoco_ars.json",
    "share/README.md",
    "supabase/README.md",
    "supabase/migrations/20261202000000_robot_library.sql",
)


def execute(command: list[str], log: Path, *, cwd: Path = PROJECT, env=None, timeout: int = 300) -> None:
    print("Running " + " ".join(command), flush=True)
    try:
        result = subprocess.run(command, cwd=cwd, env=env, stdout=subprocess.PIPE,
                                stderr=subprocess.STDOUT, text=True, timeout=timeout)
    except subprocess.TimeoutExpired as error:
        captured = error.stdout or b""
        log.write_text(captured.decode(errors="replace") if isinstance(captured, bytes) else captured)
        raise SystemExit(f"Build timed out after {timeout}s; see {log}") from error
    log.write_text(result.stdout)
    if result.returncode or re.search(r"^(SCRIPT ERROR:|ERROR:)", result.stdout, re.MULTILINE):
        print(result.stdout[-8000:])
        raise SystemExit(f"Build failed; see {log}")


def copy_notices(destination: Path, with_evidence: bool = True) -> None:
    notices = destination / "licenses"
    notices.mkdir(exist_ok=True)
    sources = {
        "Noto-OFL.txt": PROJECT / "assets/fonts/OFL.txt",
        "Pretendard-OFL.txt": PROJECT / "assets/fonts/Pretendard-OFL.txt",
        "JetBrainsMono-OFL.txt": PROJECT / "assets/fonts/JetBrainsMono-OFL.txt",
        "Lucide-LICENSE.txt": PROJECT / "assets/icons/lucide/LICENSE",
        "Godot-LICENSE.txt": PROJECT / "tools/release/licenses/Godot-LICENSE.txt",
        "CC-BY-4.0.txt": PROJECT / "tools/release/licenses/CC-BY-4.0.txt",
        "Godot-COPYRIGHT.txt": PROJECT / "tools/release/licenses/Godot-COPYRIGHT.txt",
        "NSIS-COPYRIGHT.txt": PROJECT / "tools/release/licenses/NSIS-COPYRIGHT.txt",
        "Beehave-LICENSE.txt": PROJECT / "addons/beehave/LICENSE",
        "Godot-State-Charts-LICENSE.txt": PROJECT / "addons/godot_state_charts/LICENSE",
        "Kenney-Interface-Sounds-LICENSE.txt": PROJECT / "assets/kenney/interface-sounds/LICENSE.txt",
    }
    for name, source in sources.items():
        shutil.copy2(source, notices / name)
    for name in ("LICENSE", "THIRD_PARTY_NOTICES.md", "README.md"):
        shutil.copy2(PROJECT / name, destination / name)
    # Branch previews leave out docs/evidence (about 230 MB of captures and logs): four site
    # copies with it exceed the 1 GB limit of GitHub Pages. Releases keep it.
    skipped = ["*.tmp", "*.bak"] + ([] if with_evidence else ["evidence"])
    shutil.copytree(PROJECT / "docs", destination / "docs", ignore=shutil.ignore_patterns(*skipped))
    for name in DOCUMENTATION_REFERENCES:
        target = destination / name
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(PROJECT / name, target)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", default=os.environ.get("GODOT", "godot"))
    parser.add_argument("--version", default="development")
    parser.add_argument("--output", type=Path, default=PROJECT / "build")
    parser.add_argument("--platforms", nargs="+", choices=["Web", "Linux", "Windows", "macOS"],
                        default=["Web", "Linux", "Windows", "macOS"])
    parser.add_argument("--web-template", type=Path, help="Use the template from build_web_template.py (Linux/Windows hosts)")
    parser.add_argument("--makensis", default=os.environ.get("MAKENSIS", "makensis"))
    args = parser.parse_args()

    if not re.fullmatch(r"[A-Za-z0-9._-]+", args.version):
        parser.error("Version must contain only letters, numbers, dots, hyphens and underscores")
    if args.web_template and ("Web" not in args.platforms or sys.platform not in {"win32", "linux"}):
        parser.error("--web-template requires a Web export on a Linux or Windows host")
    actual = subprocess.check_output([args.godot, "--version"], text=True).strip()
    if actual != BUILD:
        parser.error(f"Expected {BUILD}, got {actual}")
    initial_commit = subprocess.run(["git", "rev-parse", "HEAD"], cwd=PROJECT, capture_output=True, text=True)
    initial_status = subprocess.run(["git", "status", "--porcelain"], cwd=PROJECT, capture_output=True, text=True)
    output = args.output.resolve()
    web_template = None
    write_identity(PROJECT)
    logs = output / "export-logs"
    logs.mkdir(parents=True, exist_ok=True)
    (output / ".gdignore").touch()
    if "Windows" in args.platforms and not shutil.which(args.makensis):
        toolchain = output / "nsis-toolchain"
        args.makensis = str(install_nsis(toolchain))
        os.environ["NSISDIR"] = str(toolchain / "usr/share/nsis")

    execute([args.godot, "--headless", "--path", str(PROJECT), "--editor", "--import", "--quit"], logs / "import.log")
    base = [args.godot, "--headless", "--path", str(PROJECT)]
    with tempfile.TemporaryDirectory(prefix="ssok-browser-layout-") as temporary:
        environment = (dict(os.environ, APPDATA=temporary, LOCALAPPDATA=temporary) if os.name == "nt"
                       else dict(os.environ, XDG_DATA_HOME=temporary, XDG_CONFIG_HOME=temporary))
        execute(base + ["--language", "en", "--script", "res://tools/ci/browser_layout.gd", "--",
                        str(logs / "browser-layout.json")], logs / "browser-layout.log", env=environment, timeout=105)
    artifacts = []
    filenames = {"Web": "index.html", "Linux": "ssok.x86_64", "Windows": "ssok.exe", "macOS": "ssok.zip"}
    for platform in dict.fromkeys(args.platforms):
        filename = filenames[platform]
        destination = output / platform.lower()
        destination.mkdir(exist_ok=True)
        # Fresh directories avoid accidentally publishing stale output from earlier builds.
        for old in destination.iterdir():
            if old.is_dir():
                shutil.rmtree(old)
            else:
                old.unlink()
        export = base + ["--export-release", platform, str(destination / filename)]
        log = logs / f"{platform.lower()}.log"
        workshop_pack = None
        if platform == "Web" and args.web_template:
            with tempfile.TemporaryDirectory(prefix="ssok-web-template-") as temporary:
                # Keep the optimized template out of the user's official install.
                environment = (dict(os.environ, APPDATA=temporary) if os.name == "nt"
                               else dict(os.environ, XDG_DATA_HOME=temporary, XDG_CONFIG_HOME=temporary))
                godot_dir = "Godot" if os.name == "nt" else "godot"
                template = Path(temporary) / godot_dir / "export_templates" / f"{VERSION}.stable/web_nothreads_release.zip"
                template.parent.mkdir(parents=True)
                shutil.copyfile(args.web_template, template)
                web_template = {"kind": "size-optimized", "sha256": digest(template)}
                execute(export, log, env=environment)
        else:
            execute(export, log)
        if platform == "macOS":
            extract_macos(destination / filename, destination)
            (destination / filename).unlink()
            audit_macos(destination / "ssok.app", logs / "macos-bundle.json")
        elif platform == "Windows":
            audit_windows(destination / filename, logs / "windows-binary.json")
        # The preview workflow passes the commit id as the version; releases pass a version number.
        copy_notices(destination, with_evidence=re.fullmatch(r"[0-9a-f]{40}", args.version) is None)
        if platform == "Web":
            (destination / ".nojekyll").touch()
            html = (destination / filename).read_text(encoding="utf-8")
            if not re.search(r"(?:const|var) GODOT_THREADS_ENABLED\s*=\s*false", html):
                raise SystemExit("Web export must be single-threaded for GitHub Pages")
            workshop_pack = split_web_pack(destination)
            if web_template is None:
                web_template = {"kind": "installed"}
            web_template["wasm_sha256"] = digest(destination / "index.wasm")
        elif platform == "Linux":
            with tempfile.TemporaryDirectory(prefix="ssok-export-smoke-") as temporary:
                environment = dict(os.environ, XDG_DATA_HOME=temporary, XDG_CONFIG_HOME=temporary)
                execute([str(destination / filename), "--headless", "--quit-after", "5"], logs / "linux-startup.log", cwd=destination, env=environment)
        pack = destination / ("index.pck" if platform == "Web" else "ssok.pck")
        if platform == "Linux" and not pack.exists():
            pack = destination / "ssok.x86_64.pck"
        elif platform == "macOS":
            pack = destination / "ssok.app/Contents/Resources/ssok.pck"
        with tempfile.TemporaryDirectory(prefix="ssok-pack-audit-") as temporary:
            audit_args = [str(pack), str(logs / f"{platform.lower()}-resources.json"), platform]
            if workshop_pack:
                audit_args.append(str(workshop_pack))
            execute([args.godot, "--headless", "--path", temporary, "--script", str(PROJECT / "tools/ci/check_export.gd"),
                     "--", *audit_args],
                    logs / f"{platform.lower()}-resources.log", cwd=Path(temporary))
        suffix = {"Web": "web", "Linux": "linux-x86_64", "Windows": "windows-x86_64", "macOS": "macos-universal"}[platform]
        archive = output / f"ssok-{args.version}-{suffix}.zip"
        package_zip(destination, archive)
        products = [archive]
        if platform == "Windows":
            installer = output / f"ssok-{args.version}-windows-x86_64-setup.exe"
            build_installer(destination, installer, args.version, args.makensis, logs / "windows-installer.log")
            products.append(installer)
            installer_archive = output / f"ssok-{args.version}-windows-x86_64-installer.zip"
            with zipfile.ZipFile(installer_archive, "w", zipfile.ZIP_DEFLATED) as package:
                package.write(installer, installer.name)
            products.append(installer_archive)
        for product in products:
            with product.open("rb") as stream:
                checksum = hashlib.file_digest(stream, "sha256").hexdigest()
            artifacts.append({"file": product.name, "sha256": checksum, "bytes": product.stat().st_size})
    commit = subprocess.run(["git", "rev-parse", "HEAD"], cwd=PROJECT, capture_output=True, text=True)
    status = subprocess.run(["git", "status", "--porcelain"], cwd=PROJECT, capture_output=True, text=True)
    metadata = {"version": args.version, "godot": BUILD, "commit": initial_commit.stdout.strip(),
                "dirty_worktree": bool(initial_status.stdout.strip() or status.stdout.strip()),
                "source_changed_during_build": initial_commit.stdout != commit.stdout or initial_status.stdout != status.stdout,
                "artifacts": artifacts}
    if web_template is not None:
        metadata["web_template"] = web_template
    (output / "release.json").write_text(json.dumps(metadata, indent=2) + "\n")
    (output / "SHA256SUMS").write_text("".join(f"{a['sha256']}  {a['file']}\n" for a in artifacts))
    print(json.dumps(metadata, indent=2))


if __name__ == "__main__":
    main()
