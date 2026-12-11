# Build, verify and publish ssok

The runtime is pinned to **Godot 4.7.2**, GDScript, GodotPhysics3D and GL Compatibility.
The official build is `4.7.2.stable.official.ed1daf0bf`. Python services and training tools are
developer tools; exported applications contain neither a Python runtime nor API credentials.

## Reproduce on Linux x86_64

Use Python **3.14.7**. Run from the repository root:

```sh
python3 tools/ci/install_godot.py --templates
python3 -m venv build/venv
build/venv/bin/python -m pip install -r tools/ci/requirements-lock.txt
build/venv/bin/python tools/ci/verify.py --godot "$PWD/build/toolchain/godot"
build/venv/bin/python -m pip install SCons==4.10.1
build/venv/bin/python tools/ci/build_web_template.py
build/venv/bin/python tools/ci/build.py --godot "$PWD/build/toolchain/godot" --web-template build/web-toolchain/web_nothreads_release.zip --version "$(git rev-parse HEAD)"
build/venv/bin/python -m playwright install chromium
build/venv/bin/python tools/ci/browser_smoke.py
build/venv/bin/python tools/ci/browser_authoring.py
build/venv/bin/python tools/ci/browser_physics.py
build/venv/bin/python tools/ci/browser_learning.py --directory build/web --output build/browser-learning
build/venv/bin/python tools/ci/browser_workshop_pack.py
```

On a minimal Linux image, use `python -m playwright install --with-deps chromium` to install
the browser's system libraries. The installer checks the SHA-256 of both official archives
before extraction. Templates are installed into the normal Godot data directory; only the
Linux x86_64, single-threaded Web, Windows x86_64 and macOS Universal 2 templates are extracted. The template archive download
is approximately 1.28 GB. `build/.gdignore` keeps tooling and environments outside the importer.

The build creates:

- `build/web/index.html` and its neighboring WebAssembly/resource files.
- `build/linux/ssok.x86_64` and its neighboring PCK; keep them together.
- `build/windows/ssok.exe` and `ssok.pck`, a portable Windows x86_64 ZIP and a per-user `*-windows-x86_64-setup.exe`.
- `build/macos/ssok.app` and a `*-macos-universal.zip` supporting Intel and Apple Silicon.
- Versioned ZIP archives, `build/SHA256SUMS`, and `build/release.json` with engine/commit identity
  and a flag identifying any uncommitted source changes.
- Export and desktop-startup logs, plus the exported resource manifests under `build/export-logs/`.
- `build/export-logs/browser-layout.json` records actual control positions at the browser test
  viewport, derived by Godot from the same UI source and fonts as the export.
- `build/browser-smoke/` with real Chromium screenshots and console results.
- `build/browser-authoring/` with saved/reopened project JSON, persistence/import results and
  screenshots of project controls, blocks and the compact desktop layout.
- `build/browser-physics/` with the actual WebAssembly walking/release measurements, source
  fingerprints and browser screenshots.
- `build/browser-learning/` with all five course starters, measured outcomes, the downloaded
  challenge and the stopped-loop capture.

The export resource audit rejects developer tools, tests, documentation, Blender source files
and environment files in the application pack. The project license, third-party notices, README
and documentation snapshot accompany every archive as ordinary files beside the application.
The small source documents, reference policy and code examples linked from that snapshot are
also bundled at their original relative paths, so those links work offline. They are outside
the application pack; development and training still use a complete source checkout.
The Web preset explicitly disables threads, extensions, PWA service workers and simulated
cross-origin headers. It runs on a normal static host, including GitHub Pages.
CI builds a smaller Web template from the same pinned Godot source and Emscripten 4.0.20
([ADR 0055](adr/0055-web-title-first-loading.md)). It leaves out the modules, subsystems and
classes ssok does not reach and compiles a GLES3 shader variant, including the default scene
shader, when it is first bound ([ADR 0056](adr/0056-web-route-warm-up.md)). The
compiler flags, source pins, source patches and checksums are recorded in
`build/web-toolchain/web_nothreads_release.json`. `--web-template` uses an isolated template
directory and does not touch the installed editor or desktop templates. Omitting it uses the
installed standard Web template for local diagnosis. The editor's direct Web export is monolithic.

The left-out classes are listed in `tools/ci/web_template.build`. A script, scene or resource
that names one fails only in the Web export, so the test suite runs
`python tools/ci/web_build_profile.py --check`. To use such a class, regenerate the list with
`--write --godot <editor>` and rebuild the template.

The packaging step splits the exported resources. `index.pck` opens the title: its scripts and
scenes, its messages in every language, glyph subsets of the UI fonts and ICU data without the
word dictionaries. `content-<hash>.pck` holds everything else and `workshop-<hash>.pck` the
geometry. The page downloads both once the engine has arrived, and the game mounts them behind
the title; the stage list waits for the content pack and the other routes for both, on the
loading screen. While the title is up the game compiles the routes' scripts a few at a time
(`web_warm.txt` in the content pack) and the page prebuilds the first missions' WebGL programs
from `shaders-<hash>.json` ([ADR 0056](adr/0056-web-route-warm-up.md)). A worker downloads and
compiles `index.wasm` while the page opens WebGL and audio. Deploy the contents of `build/web`
together, including the hashed packs, the shader list and `.nojekyll`. A failed download is
recoverable from the title or the stage list. The browser pack gate checks that the title starts
with the deferred packs held back, one fetch per pack, elementary/middle/high mission entry and
return, and recovery in all four locales.

The shader list `tools/ci/web_shaders.json` must match the programs the build links. CI captures
them again with `python tools/ci/web_shader_warmup.py --directory build/web --check`. After a
change to materials, shaders, environments or the mission scenes, build the Web export and run:

```sh
build/venv/bin/python tools/ci/web_shader_warmup.py --directory build/web --write
```

Then build the Web export again so it ships the new list.

After changing text that the title, Settings or the loading screen can show, regenerate the
boot fonts and import them (`fontTools` comes with `tools/ci/requirements-lock.txt`):

```sh
build/venv/bin/python tools/ci/web_boot.py fonts --write
"$PWD/build/toolchain/godot" --headless --path . --import --quit
```

`docs/evidence/web_load_perf_2026-12-11/README.md` records the cold-load timing;
`docs/evidence/web_load_perf_2026-12-10/README.md` the Pages root rollout/rollback.

The layout capture first follows the default router through all Stage sessions and Lab.
The smoke gate opens the default title, selects the Arm gripper stage, confirms Show solution,
then uses Run and Reset robot. Current route anchors use `game_*` and `lab_*`;
legacy unprefixed anchors remain for the opt-in `ssok_workshop`/`ssok_verify` tools.
The learning gate sets `?ssok_verify=1&ssok_workshop=0` to observe the course from the title.
It follows Next stage, loads answers through Hint or Show solution, and checks tier 1 power
connections and physics measurements. It opens the standalone challenge panel separately to
verify the portable wall challenge download and Stop a running loop.
The removed opening briefing has no `game_start_*` anchors; native verification now confirms
the solution and opens the Code workflow chip. Layout failures exit nonzero, with a 90-second
script deadline and a 105-second build-process deadline. Regenerate anchors from the exact source
and isolated user data; saved projects must not leak into capture.

## Verification and failure reporting

`tools/ci/verify.py` discovers every `tests/*_check.gd`, Python test module under `tests/` and
`tools/`, and adds the humanoid walking/backward/pickup/running/link-order variants. It imports
the project and loads the main scene first. Each Python test file runs in a separate interpreter
to prevent module-level patches from leaking between suites. An authenticated loopback mock
HTTP bridge remains alive for the Godot transport tests. Actual OpenAI calls are disabled.

Godot user data/config/cache are redirected to a temporary directory. Personal saved projects,
language settings and learning scenarios are not modified.
Windows also redirects `APPDATA` and `LOCALAPPDATA`; timeout cleanup reaps the owned child tree.
The camera and goal checks run both their headless rejection path and actual rendered path.
The camera-rest and scoped-Stop bridge regressions require rendering. The full suite never
replaces those with headless smoke checks: on a Linux host without a display, run
`xvfb-run -a -s "-screen 0 1600x1000x24" python tools/ci/verify.py --godot /absolute/godot`.
CI installs Xvfb/Mesa and runs the same full inventory. Tokens are ephemeral fixture credentials.
The rendered idle-drift check uses normal desktop frame pacing so 600 physics ticks measure
ten seconds under the real decision watchdog. The rendered drive/Stop lifecycle case also
exercises slower simulation under the suite's fixed 60 FPS setting.
The checks share that temporary root; a test that changes a persisted language or preference
must restore the original bytes (or remove a newly created file) before returning.
On Windows with a legacy default code page, use inherited UTF8 for Python child suites.
The parent interpreter's `-X utf8` does not propagate to a separately launched interpreter.
Set `PYTHONUTF8` only for this invocation and restore its prior value:

```powershell
$ssokPreviousPythonUtf8 = $env:PYTHONUTF8
try {
    $env:PYTHONUTF8 = '1'
    & '.\build\venv-native\Scripts\python.exe' tools/ci/verify.py --godot '.\build\toolchain-windows\Godot_v4.7.2-stable_win64.exe' --output build/verification-native
} finally {
    $env:PYTHONUTF8 = $ssokPreviousPythonUtf8
}
```

The [r7 observed recovery](evidence/agent_camera_2026-10-10/completion/release-current-ui-r7/README.md)
retains the initial81/2 and focused2/0 separately; this process setting does not change the app.

Each check has a timeout; a failure does not skip later checks. `results.json`, `junit.xml`, `SUMMARY.md` and individual logs retain
every result. Any failed check returns a failing exit status. The running and new-kit acceptance
checks are included; known limitations are not silently marked as expected passes.
The runner passes its selected engine through `GODOT`; both optional bridge CLIs honor that
environment variable, with an explicit `--godot` taking precedence. The real MCP transport
check deliberately removes executable lookup from `PATH` to cover the clean CI environment.

For a focused development check, use `--match 'project|localization'`; `--list` prints the check
inventory. A filtered run is not the complete release gate. The browser smoke verifies loading,
WebGL startup and basic canvas input. Its screenshots still require visual review; complete
save/reopen, JSON transfer and block editing are verified by `browser_authoring.py` using actual
IndexedDB persistence, page reload, confirmation and downloaded JSON comparisons. An isolated
browser context pastes synthetic JSON through the clipboard and Ctrl+V into the Godot canvas;
DOM text insertion does not enter these fields. Browser checks are independent CI gates;
each runs after a successful export/setup even if another browser check fails, and screenshots
and partial results are uploaded on failure.
CI allows 10 minutes each for smoke and physics and 20 minutes each for authoring and learning.
The 80-minute build job also covers setup, export and artifact uploads.
Screenshots capture Chromium's actual view through CDP; Godot draws its own fonts, so these
captures do not wait for DOM-font stabilization. Stages and partial results are written as work proceeds.
The Web-only `WebClipboard` bridge preserves a trusted browser paste before Godot's native text
editing action; it requests no clipboard permission in the product (see [ADR 0016](adr/0016-native-browser-paste.md)).
Canvas clicks use the build's named control anchors rather than fixed button coordinates. When
checking a deployed URL, keep the matching local build and its layout manifest available.
Four-language UI and learning flows require their dedicated checks and release review.
No finite test suite certifies real hardware, every browser or every possible learner assembly.

`browser_physics.py` uses the `?ssok_verify=1` read-only observer to measure the actual bundled
learned starter through real Run-mode clicks and W input. Its 720-interval walking snapshot and
90-interval released-command snapshot do not grow when browser polling is delayed. It checks the
same app displacement, heading, uprightness and height gates, unchanged graph/runtime fingerprints,
and positive collision-sole clearance for both feet. The observer exposes no command/setter API
and never pauses the simulation; ordinary URLs do not activate it. See [ADR 0017](adr/0017-read-only-browser-physics-evidence.md).
Run this against the exact exported or deployed build; native policy evaluation alone is not Web evidence.
The corrected [clean `6470757` checkpoint](evidence/browser_clean_6470757_2026-09-22/README.md)
passes all three Chromium gates and Linux startup. Its actual 12-second Web walk travels 0.429205 m,
with 0.029757 m lateral drift, 4.3922 degrees yaw, both feet lifting and uprightness 0.999834 after
stopping. Both latest GitHub verify/build runs also pass. This checkpoint is private; publication,
anonymous interaction and the remaining locomotion requirements still block the complete release.

The following earlier results use the historical actuator implementation; ADR0020 explains why
they cannot certify the current torque cap. The [22 September review snapshot](evidence/browser_2026-09-22/README.md) passed this real Chromium
WebAssembly gate: 0.429881 m forward in 12 seconds, 0.070111 m lateral, 12.807° yaw, minimum
uprightness 0.958920, both feet lifting, and uprightness 0.999881 after stopping. Its raw result and
exact archive/payload hashes are retained. That dirty review snapshot is not a completed public
release; every clean release build must pass all browser gates independently.

The subsequent [clean `0b2fe24` checkpoint](evidence/browser_clean_0b2fe24_2026-09-22/README.md)
exported Web/Linux successfully and passed smoke and full authoring. Its physical browser gate
failed: lateral displacement was 0.101064 m against the unchanged 0.10 m limit. The exact build,
raw failure, fingerprints and separate native start-time diagnostics are retained. This checkpoint
does not approve release; the earlier review episode does not override its failure.
The same exported bytes also passed the complete project/clipboard/block authoring flow twice in
fresh Chromium contexts. Both raw results and reviewed compact/editor screenshots are linked from
that evidence page. Input steps wait for Godot's next canvas frames before acting on changed UI.

## Local Web preview

```sh
python3 -m http.server 8060 --bind 127.0.0.1 --directory build/web
```

Open `http://127.0.0.1:8060/` in desktop Chromium with WebGL 2. The retained browser checks use
Chromium; Firefox and other browsers have not completed this release's interaction/physics gates.
Keep all exported filenames intact; opening `index.html` directly via `file://` is unsupported.
Use a keyboard and mouse. The public static demo does not host the optional Python API bridge.

## Run the Linux build

Extract the Linux x86_64 ZIP and keep `ssok.x86_64` and its neighboring PCK file together.
From the extracted directory, run:

```sh
chmod +x ssok.x86_64
./ssok.x86_64
```

The bundled executable contains the engine; running it does not require installing the Godot editor
or Python developer tools. This desktop artifact targets Linux x86_64, not Windows or macOS.

## Install on Windows

Run `ssok-VERSION-windows-x86_64-setup.exe`. The installer uses the current user's
`LocalAppData/Programs/ssok`, creates Start-menu shortcuts and an Apps uninstall entry,
and requires no administrator rights. It supports English, Korean, Chinese and Japanese.
CI and release ZIP uploads include a separate `*-windows-x86_64-installer.zip` containing
that same setup executable, so existing ZIP-only upload steps keep working.
The portable ZIP also works: extract it and launch `ssok.exe` beside `ssok.pck`.
No Godot editor, Python, login or API key is needed.

Uninstall removes only files shipped by this package. Saved projects in Godot's user-data
folder and extra files added inside the installation folder are preserved. This release
candidate has no publisher code-signing certificate; Windows can show an unknown-publisher
or SmartScreen warning. Do not represent the package as signed.

## Install on macOS

Extract `ssok-VERSION-macos-universal.zip` with Finder, then drag `ssok.app` to Applications.
Keep the accompanying license/documentation files for offline reference. The Universal 2
binary includes Intel x86_64 and Apple Silicon arm64. Executable permissions, Mach-O slices,
ad-hoc signature presence and signed resource hashes are checked during packaging.
An `.app` ZIP is supported from Linux; a native DMG requires macOS tooling.

The app has an ad-hoc signature, not Apple Developer ID signing/notarization. A downloaded
candidate may require the operating system's explicit Open Anyway flow. See Apple's
[opening an app from an unidentified developer](https://support.apple.com/guide/mac-help/open-a-mac-app-from-an-unidentified-developer-mh40616/mac).
No certificate, developer subscription or credentials are provisioned by this build.
The exported Mac app must receive its own real-device interaction check before claiming
verified macOS behavior; Linux structure/signature checks do not establish that result.
The owner authorized shared `ai-macmini` on2026-10-11 for allowlisted ssok game/test/app bytes only. Never transfer the private vault, task/handoff state, backups, credentials, cookies or actor transcripts. Preserve original app/package bytes; source/editor and exported-executable verification remain distinct.

The native Windows verifier is developer tooling. Run `tools/ci/windows/verify_installer.ps1`
from a PowerShell STA session with `-Installer`, `-Work` (a new path) and `-Layout` pointing to
that exact build's `export-logs/browser-layout.json`. It refuses an existing ssok install,
uses native Windows mouse/keyboard input from the default title and stage map to confirm
each author solution, enter reference programs and clear all three stages, checking fresh isolated progress records,
captures only the foreground task app and restores the clipboard, and tests per-user installation, shortcuts, registration,
uninstallation and preservation of an extra synthetic user file.

For a focused desktop export on Linux:

```sh
python3 tools/ci/build.py --platforms Windows macOS --version 0.1.0
```

Windows builds use an existing NSIS 3 compiler or automatically download SHA256-pinned
Debian NSIS 3.08 tools into the isolated output directory without administrator access.
`--makensis /path/to/makensis` selects an existing compiler, and a rootless extracted NSIS uses
`NSISDIR=/path/to/usr/share/nsis`. Default builds export all four targets. Every target's
PCK is audited for development-only resources and the bundled workshop font. The Web preset
also excludes construction-kit and modular-humanoid source OBJ directories, whose baked mesh
resources stay in the pack. Windows runtime verification runs separately on native Windows;
Mac validation status is recorded separately rather than inferred.

## Optional foreground AI operator

The operator is a separate developer ZIP, with its own version and source identity;
the Godot application, Python, Codex CLI and existing ChatGPT login remain external.
From a clean checkout run `python -m tools.ci.operator_package --out build/ssok-operator.zip`.
The explicit allowlist contains eight camera/operator modules, Windows local-setup
and foreground-launch commands, pinned MCP requirements, license, instructions and
module identity hashes. The launcher checks preparation before polling the app;
explicit setup installs into the archive's own `.operator-venv`, with no global install.
It includes no checkout, credentials, environments, evaluator or private session files.
See [operator setup and limits](../tools/app_control/OPERATOR.md). No Git installation
is needed in the extracted archive. This local draft is not a public release.

## GitHub Actions and release

`.github/workflows/ci.yml` verifies pull requests and pushes. A successful full check is required
before exporting the targets. The workflow retains verification logs even on failure, and uses
official GitHub Actions pinned by commit SHA. Python dependencies are pinned in the lock file.

The current v0.2.0 site uses `gh-pages` branch-root delivery (see below). For an intentional migration to workflow delivery, set **Settings → Pages → Source → GitHub Actions** and verify the new payload/anonymous URL. Pushes (including `main`) verify and build without publishing. To publish a reviewed revision through that workflow,
run the workflow manually on that revision with `deploy` checked.
The `github-pages` environment reports the resulting URL. Publishing a GitHub Release triggers
the same validation/build and attaches platform ZIPs (including the ZIP containing Windows setup), hashes and metadata
to that existing release.
Existing release assets are not silently overwritten. A tag or a build alone is not evidence of
a successful public deployment: open the final URL anonymously and run the browser smoke with
`--url https://OWNER.github.io/ssok/` after publication.

## Preview deployment

Push a `feat/**` or `ci/**` branch containing `.github/workflows/preview.yml` to export Web only.
The workflow summary links to `https://bum-boo.github.io/ssok/preview/<branch-slug>/`.
A preview is built with the commit id as its version and leaves out `docs/evidence` to stay within the Pages size limit.
Slugs replace non-alphanumeric runs in the lowercase branch with `-` and keep up to 80 characters,
then append `-` and the first 12 SHA-256 hex characters of the original name; pushes replace that preview.
Rerun the latest branch run with **Actions → Preview ssok on the web → Re-run all jobs**;
or use **Run workflow** on that branch once the workflow is present on the default branch.
Pages must still serve `gh-pages` at `/`; root/release files are preserved and a Pages build is requested.

## Upstream references

- [Official Godot 4.7.2 release and downloads](https://github.com/godotengine/godot/releases/tag/4.7.2-stable)
- [Godot Windows export](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_windows.html)
- [Godot macOS Universal 2 export and ad-hoc signing](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_macos.html)
- [Godot single-threaded Web export and hosting](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_web.html)
- [GitHub custom Pages workflows](https://docs.github.com/en/pages/getting-started-with-github-pages/using-custom-workflows-with-github-pages)
- [Godot license and third-party notices](https://godotengine.org/license/)

This build tooling changes no in-app text; existing PO catalogs remain current. The new
installer uses NSIS language packs and translates its architecture message in all four languages.

### Browser authoring on local graphics

`browser_authoring.py --hardware --executable /path/to/chrome` uses the local display and OpenGL,
matching the learning check's optional graphics mode. Omit `--hardware` for CI's headless
SwiftShader path. Rebuild or regenerate `browser-layout.json` with the same application source
when changing the board block catalog: the authoring check uses its semantic Wait index.

## Owner-authorized publication on 2026-09-30

[ADR0027](adr/0027-current-workshop-public-release.md) uses frozen v0.2.0 source `af1973b` and all four exports. Private preparation hit GitHub artifact quota; public native/browser result uploads subsequently succeeded. The selected delivery still commits the exact verified Web payload to `gh-pages` with `.nojekyll`, and Pages serves its root. Final archives, Windows setup, `release.json` and `SHA256SUMS` are attached directly to the versioned GitHub Release. No old artifacts are deleted and billing is unchanged.

This branch deployment is explicit; ordinary main pushes do not publish new application bytes. Match deployed payload hashes to the frozen build and exercise the anonymous URL after Pages completes. When attaching verified assets directly, inspect and cancel only that release's duplicate `release` event run before it tries to attach a separate rebuild. Keep the source verification run and all previous artifacts. [Publication evidence](evidence/public_release_2026-09-30/README.md) records the actual public URL, source, hashes, interactions and failed attempts. This change adds no application text or language-pack keys.


## Owner-authorized latest publication on 2026-10-11

The owner approved publishing the reviewed latest version. [Release0.3.1](evidence/public_release_2026-10-11/README.md) freezes the isolated release branch containing the Title and sanitized CLI diagnostic updates. Existing gh-pages branch-root and direct GitHub Release delivery remain. Main integration is a separate human step; a published source tag identifies the exact application commit. Full native and exact browser gates precede publication. No new Windows native window is launched; Mac source/PCK/editor/native-Title evidence remains explicitly separated. Download metadata, original rights and prior artifacts are preserved.
