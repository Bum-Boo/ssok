# Field missions 3-4–3-7 · local candidate

Base `9267eed`, branch `Aura-the-Guillotine/ssok-field-missions`. This work is limited to
Foggy pier, Greenhouse vent, Ceramics carrier and Record archive. It does not change
the other campaign recipes, the five Classic IDs, or the progress/workspace format.
Nothing was deployed, pushed, or merged. [Design](../../design/mission-worlds.md) ·
[Base candidate evidence](../mission_worlds_2026-12-08/README.md)

## Integration

1. Cherry-pick `e2e18ee` to take the isolated recipes, scenery, judging and verification
   fixtures. The recipes are dormant until the next commit is applied.
2. Apply `8b46e79` for campaign registration, outcome/UI/read-only browser call sites,
   Compact pin compatibility and locale entries. On a parallel integration branch,
   retain the other owners' available IDs, trial counts and scene branches. Add
   `FieldMissionRecipes.IDS`, rather than substituting the whole registration file.
3. Apply `340eeb2` for the field-only coach follow-up. Supplied side supports and the
   fixed card-sensor stand can have the same catalog type as the learner's missing
   part, so they must not trigger a wrong-hole warning.
4. Run `tools/docs/maintain.py --write` and review the data-model/execution-flow source
   hashes on the combined revision. Re-export and repeat the browser gate there,
   since local evidence applies only to the source named here.

## Build and judging contract

The bodies and user edits all use ConnectionGraph. New scenery and targets are level-owned.
The starter leaves a physical attachment and actual electrical links for the learner, with
an optional reference solution. The judge rejects starting the base out of its start area or
facing the wrong way. No map entry, workspace restore or solution preview starts a run.

| ID | Scene and editable build | Observed completion and important rejected case |
|---|---|---|
| 3-4 | Driven Rover, side-facing mast sonar on a standoff, and P13 lamp. Two side rails and a marked safety line. | A real short echo interruption and recovery must precede the final loss of echo. The final interruption must last at least 0.10 s, with a stop and light in the final 0.12 m for 0.4 s. An early signal or crossing the line fails. |
| 3-5 | Arm with a P0 shoulder and vent link, a mounted and powered P1/P2 sonar, an arch, and a level-owned moving box. | The box pauses at 28/16/21/19/23/28 cm. The vent must open, stay up through the boundary band for at least 1 s, and close again. A single opening/closing threshold fails. |
| 3-6 | Dash with a tray, lip beams, missing side rail, and two drive channels. The rack is 0.55 m from the tray's start. | The free, unwelded sample must remain within the tray bounds and settle. The tray must stop inside the rack for 0.5 s. Stopping short and losing the sample are separate failures. |
| 3-7 | Compact-board turntable with a graph-derived needle on servo 2 and a fixed reflectance sensor on 3. | Each dark/white card trial holds the physical beam tip within 25 mm of its own shelf for 0.4 s, then returns to centre for 0.4 s. The opposite shelf fails. Both trials use one workbench graph/code hash and only both successes write a clear. |

The standoff supplies space for the sonar PCB's protruding back. The Compact's existing
pin 3 now accepts the existing digital input tag as well as PWM; port IDs, the board
profile, and previously accepted connections are unchanged. Retry restores the free
ball's starting physics pose and clears per-attempt observations. Stage result data is
not written to the learner's robot or exported as a portable level.

## Native evidence

Source `8b46e79`. The import and main-scene smoke checks passed. The field check
passed **61 assertions**, including valid editor snaps and wires for all four starters,
then failed/retried actual runs, idle entry, start-pose rejection, all new workspace
round trips, and ordered unlocks. The successful retries use the graphs constructed
through editor APIs, not the reference graph substituted for a pass.

| ID | Observed rejection | Observed successful retry |
|---|---|---|
| 3-4 | A one-miss program signalled in the brief gap. | Short gap 0.050 s, final no-echo interval 1.133 s, leading edge at 0.805 m of a 0.830 m limit, lamp fully lit. |
| 3-5 | Closing above 18 cm instead of 24 cm dropped the vent in the boundary band. | Held high for 1.400 s through the band and closed with a 27.995 cm echo and 8.21 cm tip height. |
| 3-6 | A shortened cruise stopped outside the rack. Separately, removing the rear lip produced a physical sample exit at 1.00 s. | Tray centre x 0.618 m versus rack x 0.611 m, final speed 0.010 m/s, sample retained with maximum planar offset 0.030 m. |
| 3-7 | Always turning +35° cleared the dark card but touched the opposite shelf on the white card, without recording a clear. | Dark and white runs used the same workspace hash. Both visited their respective shelves and held at centre. Final centre error on white was 2.3 mm. |

The localization gate passed **83,979 assertions**. The bundled font still reports the
same pre-existing missing coach navigation glyphs, ▾ and ▸. The docs tool suite passed
11 tests. The Classic flow gate passed 61 assertions. The enabled campaign sweep
passed **174 assertions** on `8b46e79`, including all 21 available missions and
the preserved Classic workspace and progress. The coach follow-up on
`340eeb2` passed import, main-scene load and all 36 focused placement/checklist
assertions, including a no-spurious-warning assertion for each starter.

## Browser measurements

The first Chromium gameplay pass on `8b46e79` used the normal title, High school map
and 3-3 prerequisite. It showed the solution through the normal menu for intentional
near misses, edited code by keyboard and pressed Try again. For **3-5** it also returned
to the starter, snapped the sonar onto the standoff via pointer and keyboard, and
connected trigger, echo and power via the Wiring checklist before running. The probe
did not change app state.

| ID | Rejected program | Corrected run |
|---|---|---|
| 3-4 | Stopped and lit on the short gap at 0.308 m leading edge. | 0.067 s brief loss and a later 1.150 s sustained no-echo interval. Stopped at 0.812 m leading edge before the 0.830 m line. |
| 3-5 | Dropped the vent at the 21 cm stop with a single threshold. | Held high for 1.400 s at the intermediate stops and closed on the last 27.995 cm echo. |
| 3-6 | Shortened the cruise and stopped with the tray centre at 0.549 m, outside the rack. | Tray centre 0.624 m and speed 0.010 m/s. The sample was on the tray and all retention checks held. |
| 3-7 | Cleared the dark trial, then the wrong shelf on the white card was 22.2 mm away and correctly failed. | Both observed card colours passed on an identical workspace hash. White-card final centre error was 2.3 mm. |

The same gameplay gate passed on final application source `340eeb2`, including
retry, both card trials with identical workspace hash and reopening the final saved
workspace at idle with the same code. The fixed guide no longer misidentifies the
supplied second rail as a bad attachment. [Recorded observations](observations.json)
include the actual run data. No browser console errors. The independent browser
context and server closed, and none of their recorded processes or listeners remained
running. The optional in-browser locale picker did not respond to the driver keyboard
sequence, after the gameplay and workspace checks had passed. Locale capture is
separate from the gameplay gate.

Native visual capture on `340eeb2` rendered all four starters in all four languages
at 1152×648 (16 captures). The new labels rendered without missing glyphs. At this
size, the inherited HUD truncates some long English, Korean and Japanese headlines,
and the floating idle readout can overlap the guide. The detailed instructions in
the guide are still available. Desktop contact sheets are in
`build/field-locale-{en,ko,zh_CN,ja}.jpg`. Browser gameplay screenshots and the
browser driver's full unedited return data are in `build/field-browser-exact/`.
No touch-device, learner usability or production check was run.

## Reproduce

Godot `4.7.2.stable.official.ed1daf0bf` with the pinned single-threaded Web release
template from [BUILD](../../BUILD.md). Use private test data, not a learner profile.
The final application source `340eeb2` exports locally to `build/field-web-final/`.
Its PCK SHA-256 is `fd68956b58872b6fa449ae2aeacf5d48c4df79ea9de581bbb3b0c0484fae4499`.
The standalone archive is `build/ssok-field-missions-web-340eeb2.zip`
(SHA-256 `00f94100a9fadc8a837bd10afd0e18212b8a20da85794cee74a99b7a2aa0796e`).

```sh
godot --headless --path . --import --quit
godot --headless --path . --quit
godot --headless --path . --fixed-fps 60 --script tests/field_missions_check.gd
godot --headless --path . --fixed-fps 60 --script tests/game_flow_check.gd
godot --headless --path . --fixed-fps 60 --script tests/campaign_missions_check.gd -- enabled
godot --headless --path . --language en --script tests/localization_check.gd
godot --headless --path . --export-release Web build/field-web-final/index.html
python tools/ci/browser_field_missions.py --directory build/field-web-final --manual-sonar
godot --path . --resolution 1152x648 --script tests/field_missions_check.gd -- locale-preview
python tools/docs/maintain.py --check
python -m unittest discover -s tools/docs -p 'test_*.py'
```

The browser driver uses an isolated Chromium context and a dynamic loopback port. It
reads opt-in scene and control observations but uses title/map clicks, visible editor
controls, ordinary code paste, Run and Try again. It explicitly closes its browser
and server. The native fixture also checks real editor placement and wiring APIs,
shifted-start rejection, dropped sample, trial identity, workspace round-trip and
the intervening save/unlock boundary.
