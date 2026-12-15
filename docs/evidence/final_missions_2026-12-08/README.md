# Final mission candidate

This is the isolated Codex lane for 3-9, 3-11 and 3-12, starting from
`9267eed` on `Aura-the-Guillotine/ssok-final-missions`. At that revision the
three IDs were visible but not playable. The [December 8 design](../../design/mission-worlds.md)
and [ADR 0054](../../adr/0054-mission-worlds-and-local-progress.md) set the goals and constraints.
This is a local candidate, not a deployment or a learner study.

| ID | Starter and reference build | Stage-owned conditions / observed acceptance |
|---|---|---|
| 3-9 | Dash and linked drive; add two underside eyes on different mounts, with signal P1/P2 and power. | Two opposite offsets. See the line end, sample the gap, find the displaced lead, then follow at least 30 cm without reversing or leaving the ±15 cm corridor. The narrow lead defeats straight-line driving. |
| 3-11 | Rover and drive; add a P1 servo, 100 mm mast link, marker carrier, an L bracket, and a P2 downward eye. | Two different gate positions. The first strip cues a fold before the physical lintel, all robot parts clear the frame without contact, and the carrier rises to at least 15.5 cm while the robot rests at the second strip for 0.5 s. |
| 3-12 | Dash deck, battery and micro:bit; add drive, caster, an offset U-shaped fork, a P1 eye, and a P2 front contact button. | Black/white starting patches select opposite pockets. The same free ball settles wholly in the designated pocket for 0.5 s while docked. After release, the complete robot rests at least 12 cm clear for 0.5 s. The opposing pocket does not qualify. |

The relay uses a powered LED part as a **physical marker carrier**, not as a light
target. The intake uses a small open U bracket and two physically simulated pockets.
The ball is owned by the stage, never by a project or the learner graph. It is released
under gravity in run mode and reset on return to editing. The judge does not look
for a particular program or force a solution pose. Run waits for the replacement
colliders to synchronize before the program can read a new starting patch. Stop or
reset invalidates that queued start.

## Reproduce and integrate

Use Godot 4.7.2 stable official (`ed1daf0bf`), the matching non-threaded Web
template, Python with Playwright, and installed Chromium. Commands below are run
from the project root. Create `build/final-web` before export.

```sh
godot --headless --path . --import --quit
godot --headless --path . --quit
godot --headless --path . --fixed-fps 60 --script tests/final_missions_check.gd
godot --headless --path . --fixed-fps 60 --script tests/campaign_missions_check.gd -- enabled
godot --headless --path . --fixed-fps 60 --script tests/game_flow_check.gd
godot --headless --path . --language en --script tests/localization_check.gd
godot --headless --path . --export-release Web build/final-web/index.html
python tools/ci/browser_final_missions.py
python tools/ci/stage_identity.py --check
python tools/docs/maintain.py --check
python -m unittest discover -s tools/docs -p 'test_*.py'
```

1. Cherry-pick `9979a69` for the new modules and test drivers.
2. Cherry-pick `b353176` for registration, runtime calls, retry, translations and
   reviewed documentation, then `c52f01c` for the final physical geometry and
   placement validation, `c9dab65` for the run-input guard, `c635b20` for
   stationary-pose sampling and `ff728c5` for the final retreat calibration.
   If other lanes changed the same files, preserve their registrations and reapply
   only this lane's three IDs and hooks. Regenerate `assets/stage_runtime_identity.json`,
   the generated code map and the execution-flow review hash. Rebuild against the
   integrated revision.
3. ADR 0054 still determines unlocks. Where 3-8 or 3-10 become playable in a later
   candidate, clear that predecessor before exercising 3-9 or 3-11 in a fresh Web profile.
   There is no progress seeding in the test, and 3-12 opens only after 3-11 clears.

The browser driver opens the normal High School map, scrolls to the cards, chooses
the visible Show solution action, and pastes a small program change into the visible
Code editor. It clicks Run, observes the failure, clicks Try again, corrects the code
on the retained build and runs both layouts. The verification query exposes readbacks
and UI coordinates only. It does not inject assembly state or pass an attempt. The
native driver checks the reference mounts against the editor's alignment and
overlap rules, including the same receiving-face clipping the preview uses. It
also reconstructs the 3-9 sensors and wiring with the editor's snap and wiring
operations, then drives the resulting graph. The full manual Web rebuild of each
reference robot is outside this run.

## Observations

The bounded [physical readbacks](observations.json) retain phase events and final
measurements. Native 3-9 and 3-11 passed on `c9dab65`; the later edits change the
intake rule and reference program, not those two routes. The native 3-12 gate ran
against `ff728c5` with 12 checks and no failures.

| ID | Deliberate near miss on the real build | Native A / B at clear |
|---|---|---|
| 3-9 | Found the displaced lead, then stopped before 30 cm. A straight-only source could not acquire the displaced lead. | 30.08 / 30.11 cm followed after the recovery event. |
| 3-11 | Kept the antenna up on the first strip and hit the real lintel. | 23.08 / 23.08 cm carrier height at the receiver, no gate contact. |
| 3-12 | Settled the correct ball and released the button, but did not retreat far enough. A hardcoded branch cleared only A and did not save a clear. | 79.89 / 28.15 cm clearance after the sampled parked hold, with the whole ball still in its respective pocket. |

Chromium reproduced the near misses and the same-build retry in the default
title/map flow. All six layout runs cleared with no browser errors. The 3-9
browser run is from `c9dab65`; 3-11 and 3-12 are from `ff728c5`, with 3-12 entered
through the Next button after the relay clear. The later source changes concern
the intake only. Both loopback listeners were closed, both server threads joined,
and the isolated browser profiles were removed. The checked ports rejected new
connections after the runs.

| Web proof | Layout A / B | Screens |
|---|---|---|
| 3-9 | 30.09 / 30.11 cm followed after recovery. | [Near miss](3-9-near.png) · [Clear after retry](3-9-clear.png) |
| 3-11 | 23.08 / 23.08 cm carrier height with no frame contact. | [Near miss](3-11-near.png) · [Clear after retry](3-11-clear.png) |
| 3-12 | 82.82 / 28.15 cm clearance, ball still wholly in the selected pocket. | [Near miss](3-12-near.png) · [Clear after retry](3-12-clear.png) |

The `ff728c5` headless import, main scene load, Web export and stage identity
check completed. The export reported the existing editor ICU/template advisory.
The earlier `b353176` integration run passed Classic game flow (61 checks) and
catalog validation (82,806 checks). Its campaign run passed 168 checks and failed
two on the then-uncalibrated 3-12; do not treat that run as a full campaign pass.
The locale check reported the existing missing coach navigation glyphs. New
failure strings are in all three PO catalogs and the explicit campaign manifest.
The full four-language rendered matrix and independent classroom playtesting
were not performed. No Classic IDs, save schema, public deployment or provider
cost changed.
