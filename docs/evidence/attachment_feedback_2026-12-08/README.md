# Mechanical attachment feedback · 2026-12-08

**Local handoff** for Orca `task_7a1527b76a25` on `Aura-the-Guillotine/ssok-snap-feedback`, starting at `9fbeef2058574b41c3f6e6401c382477f0f65223`. The source is the commit containing this report. No stage definitions, other worktrees, pushes, PRs, or deployments were changed.

The learner could see free holes and a translucent part but had no lasting explicit answer to “did it attach, and to what?”. The release path also discarded the screen-space hole from the preview and re-picked by body ray. It could place a part on the floor after showing an attachable halo outside the body. The interaction follows the existing graph and input decisions in ADR 0002, 0007, 0022, 0039 and 0052. The project's [2026-09-30 experience note](../../PRODUCT_EXPERIENCE.md) recommends feedback at confirmed events. This change applies that principle to mechanical attachments without adding a fastening step or claiming a learning effect.

| Action | Observed local behavior |
|---|---|
| Hold and aim | Open compatible rings and a pinned attachment preview name the prospective counterpart. Nothing is linked yet. A floor preview explicitly says it will not attach. |
| Click or drop | The same screen-space hole is checked again. The graph commits once before displaying the aligned part, joint checks, and **Attached** with its counterpart. The graph event starts one short confirmation click. |
| Aim at an occupied or incompatible socket | X, an unseated ghost and a specific reason appear. Failed click/drop leaves the graph unchanged and the part held. A subsequent click at a free hole succeeds. |
| Place or drag onto the bare floor | The click/drop adds or moves a loose part. No mechanical joint or confirmation sound. Re-placement keeps electrical wires. |
| Undo, Redo, Escape, Run, save and reopen | Undo/Redo restore part and links together. Escape restores the exact original pose and links. Run hides the edit feedback. Saving while held cancels the unfinished edit before serialization. Reselecting the loaded part shows the actual counterpart without replaying the sound. |

## Captures

- [Lab before and after](lab-before-after.jpg) and [Stage before and after](stage-before-after.jpg) use the same camera framing, kit plate, tray beam and viewport coordinates. Each shows hover above release. Stage uses the actual Stage 4 workshop with a two-part exercise fixture, not a modification to the lesson's saved starting scene.
- [Reopen, occupied, incompatible, and loose on the floor](stage-lab-recovery.jpg) shows both workshops. The failure test uses exposed, physically linked test sockets so occupancy can be verified independently of clipping or a blocked line of sight.
- [Lab text](lab-locale-cards.jpg) and [Stage text](stage-locale-cards.jpg) show the four languages. English is 1280×800 light and ko/ja/zh_CN are 1152×648 dark. The visual check found no clipped text or missing glyphs in these cards. The screenshots contain no recorded sound.

The input driver injects native app `InputEvent` mouse and key events through Godot's real GUI and assembly input paths. Lab attaches by dragging out of the tray and releasing. Stage attaches by clicking the tray, then the scene. These are scripted real interactions in the running Godot UI, not human playtesting. The initial before run exercised the same preview/release cases before changing application sources. Raw native PNGs and logs are under the ignored `build/snap-feedback-profile/Godot/app_userdata/ssok/snap_feedback_*` and `build/` in this worktree.

## Verification

Godot `4.7.2.stable.official.ed1daf0bf` on Windows with native GL Compatibility. Use an isolated Godot app data directory when running the fixture. The screenshot driver also writes a temporary preferences file for the dark-theme capture.

```powershell
godot --headless --path . --import --quit
godot --headless --path . --quit
godot --headless --path . --language en --script tests/snap_feedback_check.gd
godot --path . --rendering-method gl_compatibility --script tests/snap_feedback_check.gd -- after-en en
godot --path . --rendering-method gl_compatibility --script tests/snap_feedback_check.gd -- after-ko ko compact dark
# Repeat the native compact command with after-ja ja and after-zh_CN zh_CN.
godot --headless --path . --language en --script tests/localization_check.gd
python -X utf8 tools/docs/maintain.py --check --base 9fbeef2
python -X utf8 -m unittest discover -s tools/docs -p test_maintain.py
```

- Import and main scene load exited 0. Native input/capture passed 134 checks for each of en, ko, ja and zh_CN. The focused headless input suite passed 122 checks, including sound-player start from the committed graph event; the sound was not independently assessed by ear.
- Other headless checks passed: halo/body-ray and mechanical transaction `snap_build_check` (38), `snap_build_input_check` (40), `assembly_snap_check`, `port_indicators_check`, `device_kit_ports_check` (346), `port_click_wiring_check` (106), `project_store_check` (32), and `stage_coach_check` (8627). The halo regression assures that an author can click within the visual halo while the direct body ray misses.
- Localization passed 76,776 checks, including explicit registration of all 12 new English strings in ko/ja/zh_CN, placeholders and glyph coverage. Documentation checks and all 10 maintenance-tool tests passed. The execution-flow source review includes the pre-existing Wave 2 kit-only UI hash changes in BlockProgramPanel, ProjectPanel and StagePanel from `cd00292`.

Native pointer/keyboard flow and saved graph were verified. No Web export/browser, physical touch device, independent design review or human merge was run here. No matching remote issue was found and none was created in this local-only task. The integration owner should review the candidate branch and handle the integration/PR, browser verification, and any desired listening test.
