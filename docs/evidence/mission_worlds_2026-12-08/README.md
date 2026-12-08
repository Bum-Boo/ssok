# Mission Worlds · local candidate handoff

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
