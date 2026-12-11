# 0056 — Prepare the Web routes past the title while the title is up

- Status: accepted; published to the official Web build on 2026-12-11 with the owner's approval.
- Date: 2026-12-11
- Implements: the owner's request to finish the Web loading work after the title-first build was published.
- Extends: [0055](0055-web-title-first-loading.md). The packs, fonts, ICU data and lean engine are unchanged.
- Partially supersedes: [0055](0055-web-title-first-loading.md), only "a route past the title waits for them": the stage list now waits for the content pack alone; missions, the Lab and the library still wait for both packs.

## Context

ADR 0055 was measured with SwiftShader up to the title. On a hardware GPU (Chrome, Direct3D 11)
the published build spent most of its time translating and linking WebGL programs, which
SwiftShader does cheaply: about 0.8 s before the title for a 3D program nothing drew with, and
about 1.2 s of the first mission's entry for the twenty programs it links. Moving the routes'
scripts out of the boot pack also moved their compilation to the moment Play is pressed
(0.35 s in one task).

## Decision

**No unused program at start.** A second source patch in `tools/ci/build_web_template.py`
stops the GLES3 scene renderer from binding its default scene shader at start. Nothing draws
with that version; it was built only to be built, and like every other variant it is now
compiled when first bound.

**The routes' scripts compile on the title.** The packaging step writes `web_warm.txt` into
the content pack: the scripts of the stage list and the workshop that the title did not
compile, each after the scripts it depends on (`web_boot.warm_order`). Once the content pack is
mounted, `scenes/app.gd` loads them in order for up to 6 ms per frame and keeps them referenced.
Scripts that preload workshop geometry, and their dependents, follow a marker and wait for the
workshop pack. A route that comes first compiles whatever is left itself.

**The first missions' programs are prebuilt.** `tools/ci/web_shader_warmup.py` records the
programs the build links from the stage list through the first mission of each world
(`tools/ci/web_shaders.json`, sources shared line by line, about 340 KB, 45 KB compressed). The
engine generates the same sources on SwiftShader and on hardware GPUs, so the capture runs
headless. The page ships it as `shaders-<hash>.json`, and once the content pack is mounted it
compiles and links them on the engine's own WebGL context with `KHR_parallel_shader_compile`,
which builds them on the browser's compile threads, and releases the objects when they are
done. When the engine links the same program, the GPU process finds it in its program cache.
Browsers without that extension skip the prebuild, since a synchronous build would hold up the
title. A failed or stale prebuild only costs the speed-up: the engine builds what it needs.
CI captures again and fails when the list no longer matches the build.

**The stage list reads the content pack only.** It no longer waits for the workshop geometry,
which keeps mounting behind it. A failed geometry download now shows the recovery screen when
a mission is opened.

## Consequences

- After a change to materials, shaders, environments or the mission scenes, the shader list
  must be captured again from a Web build (`web_shader_warmup.py --directory build/web --write`);
  CI fails until it is.
- Each engine pin change must re-apply both source patches; the build stops if one no longer matches.
- Deploying the Web build must include `shaders-<hash>.json` with the packs.
- The title does a little work per frame for about a second after the content pack arrives.
- Programs the first missions do not use (and other missions' extra programs) are not prebuilt.

## Verification

[The loading record](../evidence/web_load_perf_2026-12-11/README.md#2026-12-11-오후-경로-미리-준비)
has the hardware-GPU and SwiftShader timing, the gates that ran and what was not run.
