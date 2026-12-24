# Middle school gallery missions · local candidate

Base `9267eed`, branch `Aura-the-Guillotine/ssok-gallery-missions`. Only 2-5, 2-6, 2-10
and 2-12 move from design-only to playable on this branch. All Classic keys, existing mission
IDs and workspaces are unchanged. The formerly accessible 2-7 and 2-11 remain entry points.
No repository publication, public Web deployment, engine change, AI call or learner study.

## What the workshop observes

| Mission | Supplied build and changes | Clear and near miss |
|---|---|---|
| 2-5 Exhibition ribbon | Powered Dash without the two reflectance sensors. The learner snaps them to the two forward holes, with downward optics and P1/P2 plus power. The course uses six visible raycast strips, a mural and three rings. | Chassis centre enters all three 9 cm rings in order without leaving the 12 cm corridor. A powered straight run crosses only the first ring and leaves the corridor. |
| 2-6 Rolling moon exhibit | Rover without the low fork, driver power and motor outputs. Two 60 mm beams form the open tines, on a 60 mm crossbar and two 20 mm spacers. The moon and side-lying cup are part of a stage-owned physical setup, not the saved robot. | The same free sphere must be fully contained for 0.6 s after the rover withdraws at least 3.6 cm and stops. Driving into the cup without withdrawing cannot clear. The worktop and small cup backstop prevent resting contact tolerance from making the result flicker. |
| 2-10 Miniature tunnel | Rover without the antenna or its servo. Mount the link on the powered P1 servo. Yellow entrance/exit stripes and gauge indicate the actual roof, which is translucent and collidable. | The link folds before entry, the whole rover clears the far edge without contact, and the tip rises by at least 4.5 cm for 0.4 s while stationary. Raising inside the tunnel produces actual collision and ends the run. |
| 2-12 Mobile ticket booth | Dash deck, battery and board with no drive, caster, sensor or lamp. Build and wire the car, the downward P1 sensor and P13 lamp. The installed starting pad is a raycast surface, not a text-only colour. | The same workspace key runs on black and white pads. Within 10 cm of the correct booth, speed is at most 0.015 m/s and the lamp is lit for 0.5 s. A fixed left branch clears black but fails white; no full clear is stored. |

All four reject builds moved to the far side before the run. Reset keeps the learner's graph
and code, resets observations, and restores the stage-owned moon or the first ticket trial.
Reference solutions are optional and do not run until the learner presses Run. Poses, graph
links and runtime device/physics values determine outcomes, and the program has no access to
the gallery observer or its scene coordinates.

## Reproduce

Use the project-pinned Godot 4.7.2 editor and the official non-threaded Web template.
The template ZIP SHA-256 is
`d3ee2f08cef0cf3cf6678a6355a92a8db48ccdd35cbd2e8bfd5f0e8a0b4032a0`.

```sh
godot --headless --path . --import --quit
godot --headless --path . --quit
godot --headless --path . --fixed-fps 60 --script tests/gallery_missions_check.gd
godot --headless --path . --fixed-fps 60 --script tests/campaign_missions_check.gd -- enabled
godot --headless --path . --language en --script tests/localization_check.gd
godot --headless --path . --export-release Web build/gallery-web/index.html
python tools/ci/browser_gallery.py
python tools/ci/stage_identity.py --check
python tools/docs/maintain.py --check
python -m unittest discover -s tools/docs -p 'test_*.py'
```

The browser runner owns a loopback server on a dynamic port and a fresh Chromium context.
It closes both and writes observations and screenshots under `build/browser-gallery/`.
It drives the title and real canvas with pointer, keys and browser clipboard. Probe values
only report observations or control locations. There is no graph, storage or runtime
injection. The first page load also checks the default URL without probe parameters.

## Verification

Application source `76827f5` with the regenerated runtime identity. The local Web PCK in
`build/gallery-web/` has SHA-256
`69f6d4d6640927f296f8324494f940f6caa6249dfcc7efb3537248dbfcb00307`.
Windows Godot `4.7.2.stable.official.ed1daf0bf` passed import and main-scene load, 99 gallery
checks, 174 enabled-campaign checks and 61 Classic game-flow checks. The existing coach-glyph
warning for ▾ and ▸ was unchanged. Catalog checks passed 84,438 assertions.

Chromium 147 with software WebGL exercised all four missions on that same export. It used
the middle school map, confirmed the visible solution where applicable, edited the program,
pressed Run, saw the failure, clicked Try again, corrected the code, cleared, and reopened
the stage with the corrected code still present. For 2-5 the test reset the supplied build
after reading the optional program, attached both sensors by pointer (right first, flipping
to the rear mounting face), and completed all four signal/power cables using the Wiring
checklist. Its clear did not use the reference build. The other three used the deliberate
Show solution action for the graph.

| Mission | Observed failure | Observed retry |
|---|---|---|
| 2-5 | Straight drive left the corridor at 12.04 cm from the ribbon. | All three rings, with a maximum deviation of 3.75 cm. Both eyes saw black and white. |
| 2-6 | The moon was inside, but the fork had only moved back 0.09 cm. | The moon remained completely inside for 0.6 s after 8.09 cm withdrawal. |
| 2-10 | Raising inside produced a physical tunnel contact. | Rear edge reached x = 55.63 cm, past the exit at x = 55 cm. The tip rose 6.05 cm from its folded sample for 0.4 s with no contact. |
| 2-12 | Fixed left passed the dark trial and went down the wrong lane in the light trial. | One graph/source key passed both reflectance readings (26 and 972). Both trials stopped and lit for 0.5 s, within 5.05 and 6.27 cm of their markers. |

The early run completed 2-5 and 2-6, then the harness clicked the offscreen 2-9 button.
After adding canvas scrolling, `--late-only` completed the 2-9 prerequisite, 2-10, the
2-11 prerequisite, and 2-12 on the same PCK. [Measured results and cleanup](browser-observed.json).
Screenshots remain in ignored directories `build/browser-gallery-verified/`,
`build/browser-gallery-late/` and `build/browser-gallery-{ko-KR,zh-CN,ja-JP}/`.
All five tested loopback listeners and temporary browser profiles were removed, with no
browser errors. The first runner's offscreen timeout is retained separately from application
failures. The runtime identity check, docs check and all 11 doc-tool tests passed.

English, Korean, Simplified Chinese and Japanese were rendered at 1400 × 950 on the middle
school map and ribbon starter. The goal, assembly instructions and P1/P2 port labels were
readable in the sample. Short stepper labels and the smallest in-world placards are not
proof of readability at every scale. This is not a complete per-mission language, narrow-screen
or touch-device rendering matrix.

## Integration

Apply `3a0548a` (isolated gallery modules, translations and fixtures), then `76827f5`
(small shared registration and app hooks). The evidence commit also contains the browser
script's map scrolling fix. When combining sibling mission branches, preserve each mission's
registration and regenerate the source identity and code map instead of merging generated
hash rows. Verify the combined campaign on a separate local export.
