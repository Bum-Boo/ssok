# Mission Worlds · local candidate handoff

This is the first candidate's historical receipt. See [calibration follow-up](calibration.md)
for changes and verification after `9267eed`.

Start: `9fbeef2`. Integrated inputs: design `6e78e6f` → `213306b`, attachment feedback
`4f837f6` → `17fb78a`, UI release PR #53 through `57038da` → `17039b3`.
Nothing was pushed, published, merged into main, or added to the earlier UI deployment.

## Scope and remaining work

The map contains all 36 stable IDs. **17 are enabled**: 1-1–1-11, 2-1, 2-2, 2-7, 2-9,
2-11, and 3-3. The Classic course remains separate with the same five save keys. The
observatory starts with a ready program and passes only after a player starts an actual
run. Restoring a workspace does not run it.

- Eight recipes are behind “Coming soon”: 1-12, 2-3, 2-4, 2-8, 3-1, 3-2, 3-8, 3-10.
  Calibration found button/ramp failures, multi-surface instability, gear startup failure,
  a crane that lifted and released successfully on native but failed on Web, and approach/bay
  gaps. The simple timed reverse can already fit the bay on native, but the specified
  approach and rear sonar setup are not delivered.
- Eleven design-only cards: 2-5, 2-6, 2-10, 2-12, 3-4, 3-5, 3-6, 3-7, 3-9, 3-11, 3-12.
  These are not substitutions or playable promises.
- The candidate adds visible landmarks and observed measurements. It does not fully implement
  every narrative reaction in the brief, independently review graphic direction A, or establish
  learner usability. Separate school-grade playtesting and exhaustive alternative/near-miss physics
  coverage are still needed. Some reference builds were loaded through the UI as stated below.

## Reproduce locally

The Web destination is the ignored worktree directory `build/campaign-web/`. Use Godot
`4.7.2.stable.official.ed1daf0bf` and its single-threaded Web release template. The template
can be installed using [the pinned build procedure](../../BUILD.md); its extracted SHA-256 is
`d3ee2f08cef0cf3cf6678a6355a92a8db48ccdd35cbd2e8bfd5f0e8a0b4032a0`.

```sh
godot --headless --path . --import --quit
godot --headless --path . --quit
godot --headless --path . --fixed-fps 60 --script tests/campaign_missions_check.gd -- enabled
godot --headless --path . --language en --script tests/localization_check.gd
godot --headless --path . --export-release Web build/campaign-web/index.html
python tools/ci/browser_campaign.py --output build/browser-campaign-final
python tools/docs/maintain.py --check
python -m unittest discover -s tools/docs -p 'test_*.py'
```

For manual review, serve that folder using `python -m http.server 8080 --bind 127.0.0.1 --directory build/campaign-web`
and open the local address yourself. The browser test instead creates and closes its own loopback
server and Chromium context. The `ssok_verify=1` readbacks expose observations and control positions;
they do not create parts, change code, or start runs. Browser input is pointer/keyboard, not a
learner study or a physical device test.

## Observed results

Source `2017651`, official Windows 4.7.2 and the matching no-threads Web release template.
Native import and main scene load passed. The campaign gate passed **149 assertions**, including
the 36 IDs, 17 enabled mission starts, valid outcomes, progress/workspace isolation, unlocks,
and explicit short-drive and bad lighthouse signal cases. The same program passed both
letterpress layouts. Classic game flow passed **61**, snap integration input passed **122**,
and four-language catalog validation passed **81,953** assertions. The localization utility
reported the existing bundled-font warning for coach glyphs ▾ and ▸. The docs validator,
runtime identity validator, and 11 maintenance-tool tests passed.

Actual Chromium pointer/keyboard input cleared **1-1**, **1-2**, **2-1** and **3-3** with no
browser errors. On 1-2 it aimed at a blocked spot, clicked without committing a link, retried
the open hole, observed the counterpart name and check, left the stage, reopened it, reselected
the restored part, and ran the completed arm. The middle and high tests used the visible Show
solution menu and Run button, not direct state injection. The high test also exercised both
physical trials. Lab captured the loose floor part and a separate successful drag-to-snap.
Full Lab rejection/reopen equivalence was not rerun in Web. Native driver coverage and
four-language render captures for the attachment feature are in the
[attachment handoff](../attachment_feedback_2026-12-08/README.md).

The ignored `build/browser-campaign-exact/` directory holds status, measurements, and screenshots.
English browser captures show some existing stepper abbreviations, ellipsis in long map buttons,
and no campaign four-language screenshot matrix was run. The image cards reuse classic artwork.
No publication, touch-device check, full release suite or independent UI approval.
