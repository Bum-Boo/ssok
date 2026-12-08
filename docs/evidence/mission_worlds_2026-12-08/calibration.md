# Mission Worlds · calibration follow-up

This pass starts from `9267eed`. It touches the eight earlier physical recipes, not the
eleven delegated levels. The previously reported 17-mission candidate and attachment
coverage remain historical evidence in the [first handoff](README.md).

| ID | Measured acceptance | Deliberate near miss |
| -- | -- | -- |
| 1-12 | Actual target-plate contact lights the wired LED, then the rover reverses and stops at the start | Reverses too briefly |
| 2-3 | Actual reflectance changes drive a wired LED correctly on both layouts | Always lights despite a white patch |
| 2-4 | All four attached wheels settle on the elevated deck after traversing the ramp | Stops just before fully climbing |
| 2-8 | Holds the front switch against the cabinet before lighting the wired LED | Lights before qualifying contact |
| 3-1 | Powered, engaged 1:3 reduction achieves the measured speed ratio | Coasting is not a powered measurement |
| 3-2 | The jaws lift the stage-owned ball and release it to settle inside a physical cup | Rotates short and releases beside the cup |
| 3-8 | Approaches both surfaces below the speed limit and stops inside the distance band | Travels too fast in the measurement zone |
| 3-10 | Approaches, reverses without contact, and stops squarely inside the bay with the rear sonar in range | Stops reversing at 23 cm rather than reaching the bay |

The map keeps stable IDs and Classic save keys. An existing valid mission workspace is
still reachable if a later candidate adds a previously unavailable prerequisite.
The route exercise walks all 36 entries, saving and reopening each available workspace.
It is separate from physical acceptance testing.

## Reproducible checks

```sh
godot --headless --path . --import --quit
godot --headless --path . --quit
godot --headless --path . --fixed-fps 60 --script tests/campaign_missions_check.gd -- enabled write-progress
godot --headless --path . --language en --script tests/localization_check.gd
godot --headless --path . --export-release Web build/campaign-calibrated-web/index.html
python tools/ci/browser_campaign_calibration.py --directory build/campaign-calibrated-web --output build/browser-calibration --progress build/campaign-verified-progress.json
```

The browser harness unlocks prerequisites from real native clears, omitting target clears
and all workspaces. Real pointer and keyboard input opens each stage and its workshop,
loads its reference build, changes its program, runs near and valid attempts, retries,
and returns through the map. The test-only observer reads the measurements and screen
coordinates, but does not do the work of the player. The reference runs do not establish
learner usability, controller or touch support, or coverage of every valid build.

## Observed checkpoint

- Calibration commit `bcb4953`. Chromium on `build/campaign-calibrated-web/` rejected the
  near miss, accepted the valid program, and reopened the saved workspace on all eight
  missions, with no console errors. Use the ignored `build/browser-calibration-wave2/`
  captures except for 3-2, which passed in `build/browser-calibration-crane-retry/` after
  replacing the reference source with actual editor input on retry. The ramp's final
  attached-wheel guard was additionally exercised on native after that Web export.
- Native pre-gallery/pre-field regression on the earlier 17 missions passed 149 checks.
  The 25 enabled physical missions passed their individual start/run/near/workspace checks.
  The initial combined run reported 25 route assertions comparing raw Variant numbers to
  JSON-loaded numbers. `106186e` compares the serialized form, then the 33-mission aggregate
  route/workspace run passed 145 checks, including the three disabled IDs and Classic save.
- Gallery and field integrated through `0963c9b`. Their individual physical and Web
  receipts are [Gallery](../gallery_missions_2026-12-08/README.md) and
  [Field](../field_missions_2026-12-08/README.md). Those receipts predate their integration.
  The 33-mission combined source passed import, scene load, route/workspace, and 87,384
  localization checks, retaining the existing coach glyph warning. Web export is in
  `build/campaign-33-web/` with PCK SHA-256
  `2d957e0d16b3bd4aa51f00530a5c43ff154b229a442d4e6be6288fafa49fc733`.
- The final three levels (3-9, 3-11, 3-12) were not received for this checkpoint.
  Integrated browser input for Gallery and Field and full combined campaign and Classic
  regression are not verified on this export. Nothing was published.

To replay the combined export, run `python -m http.server 8080 --bind 127.0.0.1 --directory build/campaign-33-web`
from the worktree and open `http://127.0.0.1:8080/`.
