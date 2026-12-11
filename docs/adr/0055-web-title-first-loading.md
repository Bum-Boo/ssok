# 0055 — Start the Web export from the title's files and a lean engine build

- Status: accepted; published to the official Web build on 2026-12-11 with the owner's approval.
- Date: 2026-12-11
- Implements: the owner's request to make the Web build load three times faster.
- Extends: [0001](0001-engine-and-deployment-targets.md). The engine stays Godot 4.7.2 at the pinned source commit, GDScript only, GL Compatibility, GodotPhysics3D and single-threaded. Desktop exports and the editor are unchanged.
- Extends: [0049](0049-pretendard-type-system.md). The faces and their fallback order are unchanged; the Web title starts from glyph subsets of the same files.
- Partially superseded by [0056](0056-web-route-warm-up.md) for the stage list, which waits for the content pack only.

## Decision

**Title first.** The Web export's `index.pck` holds only what the title, its Settings window,
the loading screen and its recovery message load: their scripts, scenes, textures, their
messages in every language and glyph subsets of the UI fonts. `tools/ci/web_boot.py` derives
that set from the project: GDScript compiles every global class a script names, so the set is
the closure from the autoloads and the boot scenes. Everything else moves to a content pack
and the workshop geometry to a third pack. The page downloads both as soon as the engine has
arrived and `scenes/app.gd` mounts them after the first title frame. A route past the title
waits for them behind the existing loading screen, and a failed download is retried from the title.

**Same faces, fewer glyphs.** `assets/fonts/boot/` are subsets of the four UI font files,
generated from the text a boot script can show (`python tools/ci/web_boot.py fonts --write`).
Metrics, advances and layout rules are those of the full files. The fonts are handles on the
Web: when the content pack is mounted, each handle receives the full face. Replacing a
`FontFile`'s data in place is not an option in 4.7.2, which keeps the old FreeType face.

**ICU without word dictionaries.** The engine loads its ICU package once, at start. The Web
boot pack carries it without the five dictionaries (2.3 of 2.8 MB compressed). Line breaking
for English, Korean, Chinese and Japanese uses the rules, which stay. Lost on the Web:
dictionary line breaks for Thai, Lao, Khmer and Burmese, which the app does not offer, and
word-level selection (double click, Ctrl+arrow) inside Chinese and Japanese text, which now
selects the run. Desktop exports keep the full package.

**Lean engine.** `tools/ci/build_web_template.py` builds the Web template from the pinned
source without the modules, subsystems (2D physics, navigation, XR) and classes ssok does not
reach, and with one source patch: a GLES3 shader variant is compiled when it is first bound
rather than all variants at start. The class list is `tools/ci/web_template.build`;
`tools/ci/web_build_profile.py --check` fails when a script, scene or resource names a class
on it. The template has its own build name, `ssok_web_lean_ed1daf0bf`, which
`LearnedBipedMotion` maps to the official engine label for the frozen walking policy, as the
previous size build did. Physics source and flags are unchanged.

**Engine off the main thread.** A worker downloads and compiles `index.wasm` and hands the
module to the page, which meanwhile opens the WebGL context and the audio device that the
engine then adopts. If the worker cannot deliver, the engine loads the ordinary way.

## Consequences

- Text that is not in a boot script (a new title string added through data, for instance) is
  shown in English with the subset fonts until the content pack is mounted. The unit tests
  fail when the subsets no longer cover the boot text.
- A script, scene or resource may not name an engine class that the Web template leaves out
  until the profile is regenerated and the template rebuilt. The check runs with the tests.
- Each engine pin change must re-apply the source patch; the build stops if it no longer matches.
- The deferred packs live in the engine's in-memory filesystem, not in `user://`, which the
  browser persists.
- Restoring the ICU dictionaries on the Web costs 2.3 MB in the first download, or an engine
  change that loads a second ICU package later.

## Verification

[The loading record](../evidence/web_load_perf_2026-12-11/README.md) has the timing under
three conditions, the pack sizes, the browser gates and what was not run.
