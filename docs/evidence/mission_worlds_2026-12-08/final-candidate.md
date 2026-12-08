# Mission Worlds · final local Web candidate

This is the 36-mission candidate built from application source `73fca99` with Godot
`4.7.2.stable.official.ed1daf0bf` and its official non-threaded Web template. It keeps
the five existing Classic IDs and the same progress format. No repository push,
official Web deployment, provider call or learner study was performed.

## Replay and integrity

The locally retained ZIP is `build/delivery/ssok-campaign-36-web-73fca99.zip`.
Extract the entire ZIP to one folder and run this from that folder:

```sh
python -m http.server 8080 --bind 127.0.0.1
```

Open `http://127.0.0.1:8080/` in Chrome or Edge with WebGL 2. On Windows, `py -3`
can replace `python`. Keep the host, port, and browser profile the same to reuse
the save. Use Ctrl+C to close the server. No Internet service is needed to play the
campaign. Do not open `index.html` directly from disk.

| Item | SHA-256 |
| -- | -- |
| 23,011,718-byte ZIP | `1793793e48a707191abd6acae0970274b8d24f859ae095de829556f4719e380b` |
| Exported `index.pck` | `1364ab1f616127c9ef45dff2ef7ddc4221ca90f10e406c41bd8fc7bb65976cf0` |

`BUILD-INFO.json` in the archive contains the source and hashes of all nine Web files.
ZIP integrity and every packaged Web file hash were checked. The `.sha256` sidecar is
in the same directory. The playable export is also retained unpacked at
`build/campaign-36-release/`.

## Integrated inputs and uncovered regressions

- [Calibration receipt](calibration.md) records the eight original recipe corrections.
- [Gallery](../gallery_missions_2026-12-08/README.md),
  [Field](../field_missions_2026-12-08/README.md) and
  [Final](../final_missions_2026-12-08/README.md) are source-specific lane results.
  The final lane arrived in order `9979a69`, `b353176`, `c52f01c`, `c9dab65`,
  `c635b20`, `ff728c5`, `4f5e259`. The combined runtime identity and docs map were regenerated.
- The first combined export found a duplicate early failure branch. A blank `failure`
  field ended every Gallery attempt on the first physics frame. `6071dd1` uses a
  single non-empty-reason guard after recording the measurement. The browser proof
  for the repaired build checks both failure and clear.
- The next native sweep found intermittent physical stalling at the light dock in
  3-12. Both motors received the reverse command, but the stage plate stayed in
  contact and forward clearance scarcely changed. `d7c9f1d` gives the two actual
  dock plates a smooth surface without changing the necessary button, pocket,
  full-envelope clearance, or parked hold. Both full native final-lane reruns
  then passed (40 checks each); the browser path tests the real plate again.
- The four-language Web map exposed ten goal or hint translations that were stored
  as literal question marks in all three catalogs. `73fca99` replaces those
  corrupted entries in the catalogs and manifest. The native catalog gate now also
  rejects campaign translations without Unicode letters. This final change does
  not change the scene, robot, runtime, judge, save, or unlock code.

## Verification commands

Run the project-pinned engine from the worktree root. Create the export directory first.

```sh
godot --headless --path . --import --quit
godot --headless --path . --quit
godot --headless --path . --fixed-fps 60 --script tests/campaign_missions_check.gd -- all write-progress
godot --headless --path . --fixed-fps 60 --script tests/game_flow_check.gd
godot --headless --path . --fixed-fps 60 --script tests/gallery_missions_check.gd
godot --headless --path . --fixed-fps 60 --script tests/field_missions_check.gd
godot --headless --path . --fixed-fps 60 --script tests/final_missions_check.gd
godot --headless --path . --language en --script tests/localization_check.gd
godot --headless --path . --export-release Web build/campaign-36-release/index.html
python tools/ci/browser_campaign.py --directory build/campaign-36-release --output build/browser-representative-localized --high 3-1
python tools/ci/browser_gallery.py --directory build/campaign-36-release --output build/browser-gallery-localized --progress build/campaign-verified-progress.json
python tools/ci/browser_field_missions.py --directory build/campaign-36-release --output build/browser-field-localized-replay --progress build/campaign-verified-progress.json --manual-sonar
python tools/ci/browser_final_missions.py --directory build/campaign-36-release --output build/browser-final-localized --progress build/campaign-verified-progress.json
python tools/ci/browser_campaign_calibration.py --directory build/campaign-36-release --output build/browser-ramp-localized --progress build/campaign-verified-progress.json --ids 2-4
python tools/ci/stage_identity.py --check
python tools/docs/maintain.py --check
python -m unittest discover -s tools/docs -p 'test_*.py'
```

For Lab snapshot input, generate `build/round3-browser-layout.json` with
`godot --headless --path . --language en --script tools/ci/browser_layout.gd -- <absolute-layout-path>`
using isolated empty Godot user data, then run
`python tools/ci/browser_lab_attachment.py --directory build/campaign-36-release --layout build/round3-browser-layout.json --output build/browser-lab-localized`.
The layout file derives screen positions only. It does not prepare the Web project's save;
that is made by the browser's same pointer/keyboard actions as a player uses.

The browser prerequisites are a bounded test fixture, not an override of the mission
outcomes. It loads only previously measured native clears for 2-4 and 2-8 (Gallery),
3-2 (Field), or 3-7 (Final), and no target saves or workspaces. In the final path a real
3-8 clear opens 3-9, a real 3-9 clear opens 3-10, a real 3-10 clear opens 3-11, and
the player reaches 3-12 through 3-11's Next button. The instrumented URLs only read
canvas positions and observed results after bootstrap. The shipped normal URL uses
neither the fixture nor the evidence query.

## Observed scope

- The final gameplay revision `d7c9f1d` passed 473 campaign assertions across all
  36 missions. This covers all reference outcomes, each starter remaining uncleared
  on entry, every other starter failing an actual run, eight calibrated near misses,
  per-ID workspace round trips, and clean-profile prerequisite behavior. 1-1 is the
  deliberate exception on Run because its first lesson is to start a prepared program.
  The ramp passed after climbing with all four connected wheels, and a measurement
  using the same parked poses rejected the build when one wheel was disconnected.
- Dedicated native gates on that same gameplay revision passed 99 Gallery, 65 Field,
  and 40 Final checks. The 61 Classic flow and the 38 build, 40 attachment-input, and
  122 attachment-feedback checks passed. The Final gate exercises a hardcoded branch
  that clears only the first layout and does not save a mission clear. The locale-only
  final source passed 88,629 catalog assertions, retaining the known existing ▾/▸ font
  warning. The packaged files were extracted and the ordinary Chromium title booted
  on a fresh loopback origin without console errors.
- The `d7c9f1d` Web export passed 21 distinct campaign IDs and one Classic LED
  stage by real Chromium pointer and keyboard. Intentional measured near misses were
  tested for 2-4, the four Gallery missions, the four Field missions, and the three
  Final missions. 2-5 and 3-5 were actually assembled and wired from their supplied
  builds. 1-2 was actually assembled after a rejected target, saved, and reselected
  after returning through the map. The other mid/high routes are explicitly
  reference-build checks through the visible solution action, not manual builds.
- The Final route ran two layouts per final mission on the same recorded build/source
  key. A hardcoded decision in 3-12 succeeded in trial 1 but missed trial 2 and did not
  save the clear. The corrected program passed both and reopened with its own source
  and links. The separate Lab proof rejected an incompatible wheel on the plate,
  accepted the proper beam on retry, saved a real project snapshot and confirmed
  the attached selection after a browser reload.
- On the ZIP revision `73fca99`, the complete 3-8 through 3-12 Chromium path
  passed again. The final two-layout run measured 79.0 and 58.9 cm of full-body
  clearance, both above 12 cm. The hardcoded branch recorded exactly one trial and
  no mission clear, then retry and corrected source cleared both and reopened.
  The ramp and full Lab attachment/snapshot tests also passed on this revision.
  The Korean, Simplified Chinese and Japanese middle-school maps were inspected
  on this export to confirm that the broken text now renders as words.
- The ZIP revision also passed all 473 native campaign assertions again. Its actual
  Chromium representative routes, Classic LED, and the complete Gallery and Field
  gates passed on the same export. These include direct 2-5 and 3-5 assembly/wiring,
  same-build two-layout checks on 2-12 and 3-7, and failure without a saved clear
  when only the first layout succeeded. The earlier native dedicated lane and
  Classic receipts remain identified by gameplay revision above rather than
  presented as new runs.

The selected screenshots, complete browser observations for those cases, and
per-suite source identities are in `build/delivery/ssok-campaign-36-evidence-73fca99.zip`.
All six browser suites in that archive target `73fca99`. The test listeners were
checked closed after the runs. The evidence ZIP SHA-256 is
`07930a60e145639e5913aa8caffefde74b878b5ceb00b74bea3edf8cb888c67f`.

This verification is for keyboard and pointer Chromium on Windows and native Godot.
It is not independent learner testing, real hardware testing, a manual assembly of
every reference, a touch/other-browser certification, or proof that every alternative
valid design has been tried. Cards still reuse Classic art. The compact phase chip
sometimes abbreviates text, and a full rendered matrix of all 36 missions across all
four languages was not run.
