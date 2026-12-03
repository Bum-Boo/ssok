# Blender part mesh generator

Tested with **Blender 5.2.1 LTS** and its bundled Python. The local installation is
`~/.local/opt/blender-5.2.1-linux-x64`, available as `blender` and in the desktop application menu.
This replaces the previous remote Blender 4.5 workflow at the user's request (2026-09-15).
Official release: <https://www.blender.org/download/>.

Run from the repository root:

```sh
blender --background --factory-startup --threads 2 --python-exit-code 1 \
  --python tools/blender/make_parts.py -- \
  --out assets/parts --blend assets/blender/ssok_parts.blend
```

The generator produces deterministic OBJ+MTL assets and an editable `.blend` part library.
The library is regenerated too; keep manual Blender edits in a separately named copy.
Each library object is marked as a Blender asset and arranged on a grid. Its
`assembly_origin` property records its location before this display-only arrangement.
The `.gdignore` in `assets/blender/` keeps native source files out of Godot imports;
the game uses generated Godot meshes/materials and does not need Blender installed.

The script models Godot `(x, y, z)` as Blender `(x, -z, y)`.
OBJ export uses `forward_axis='NEGATIVE_Z', up_axis='Y'`, restoring Godot X-right, Y-up, Z-toward-camera coordinates.

After generating:

1. `python3 tools/blender/check_obj.py assets/parts` — body bounds, polygon budget, every port touches a surface.
2. `godot --headless --path . --import` — imports the new OBJs.
3. `godot --headless --path . -s tools/godot/make_materials.gd` — generates shared PBR materials and binds them to geometry-identical mesh copies.
4. `godot --headless --path . -s tools/godot/make_part_defs.gd` — rewrites `assets/parts/*.tres` from the port spec and binds the materialized meshes.
5. `godot --headless --path . --import` — imports the generated resource metadata.
6. `godot --headless --path . --quit` — loads the main scene.
7. `godot --headless --path . -s tests/assembly_snap_check.gd` and `godot --headless --path . -s tests/run_mode_check.gd` — existing assembly and servo-arm behavior.
8. `godot --headless --path . -s tests/mesh_assets_check.gd` — imported meshes, accessory connections and powered biped regression.
9. `godot --headless --path . -s tests/material_assets_check.gd` — PBR catalog values, shared resources and exact geometry preservation.

For a rendered overview, run `godot --path . -s tools/godot/mesh_preview.gd`.
It saves images under `user://mesh_previews/`. This requires a graphical display.

## Godot hardware meshes

The micro:bit, two motor drivers, ball caster and flag use the procedural mesh source in
[`hardware_meshes.gd`](../godot/hardware_meshes.gd). The LED, wheels and gear modules use the same
source, with mounting centers and physical properties from the kit catalog. Both ramps use
per-face normals on the catalog wedges.

```sh
godot --headless --path . -s tools/godot/make_hardware_meshes.gd
godot --headless --path . -s tools/godot/make_functional_parts.gd -- kit_led kit_wheel_40 kit_wheel_90 kit_gear_2 kit_gear_3 kit_env_ramp_10 kit_env_ramp_20
godot --path . --resolution 384x384 -s tools/godot/make_part_thumbnails.gd -- microbit motor_driver tb6612_driver ball_caster flag kit_led kit_wheel_40 kit_wheel_90 kit_gear_2 kit_gear_3 kit_env_ramp_10 kit_env_ramp_20
```

Supply part IDs after `--` to rebuild only those meshes or thumbnails. Thumbnails require a
graphical display. Commit the baked mesh and its tray picture with any change to the source.

## SimReady switch and desk hardware

The source table in `THIRD_PARTY_NOTICES.md` pins the three CC BY 4.0 GLBs. Download those
files into one directory outside the project. Blender 5.2.2 verifies the source hashes, removes
hidden switch internals and source textures, simplifies the geometry and exports the visible
surfaces. The runtime uses the two imported desk meshes and the baked kit button. Its front
insert OBJ stays in the construction kit's Web-excluded authoring directory.

```sh
blender --background --factory-startup --python-exit-code 1 --python tools/blender/prepare_simready.py -- /path/to/glbs
godot --headless --path . --editor --import --quit
godot --headless --path . --script tools/godot/make_functional_parts.gd -- kit_contact_button
```

The tray picture uses the complete fitted `kit_contact_button` mesh. Its resting basis and
camera framing follow `make_part_thumbnails.gd`.

## Desktop modules and Blender refits

The source for the 14 desktop parts and six refits is [lineup_meshes.py](lineup_meshes.py).
Build it with Blender 5.2.2 in background mode. Apply the shared Godot material catalog when baking.
The existing kit parts are discovered by directory. The curated tray uses its own allowlist.
The [review record](../../docs/evidence/robot_lineup_parts_2026-12-03/README.md) lists all IDs,
fixture dimensions, port names, render sheets and packed sizes.

```sh
blender --background --factory-startup --python-exit-code 1 --python tools/blender/lineup_meshes.py
godot --headless --path . --import --quit
godot --headless --path . -s tools/godot/make_construction_kit_defs.gd -- kit_servo_desk
python tools/blender/check_construction_kit.py --lineup-only
godot --headless --path . -s tests/lineup_refit_check.gd
```

The bake command accepts multiple IDs, including `stage_wall`. For the review renders,
pass an existing scratch directory and the required part IDs to
`tools/godot/export_lineup_review.gd` after `--`. The Blender review script uses
these exported baked faces and surface materials. Include the assembly parts listed in
`assembly-ports.json`. For comparisons export the six original meshes from a checkout
of `v0.3.2-library` with the same Godot script and copy their OBJ files to the scratch
directory with a `base-` prefix. Use an independent scratch directory for that export.

```sh
blender --background --factory-startup --python-exit-code 1 --python tools/blender/render_lineup.py -- <scratch>
blender --background --factory-startup --python-exit-code 1 --python tools/blender/render_lineup.py -- <scratch> robots
godot --headless --path . -s tools/godot/lineup_thumbnails.gd -- <scratch> <part IDs>
python tools/blender/lineup_sheets.py <scratch> <sheet-directory>
```

Godot crops and resamples the transparent Blender renders for the tray. The workstation
and Web load the same material-bound ArrayMesh and 128 px PNG. Authored OBJ sources
stay outside the Web pack.

## Mesh organization

- `make_parts.py`: original part geometry, axis conversion, OBJ export and optional asset library.
- `part_details.py`: casing panels, screws, ventilation, joint trim and electronic-component details.
- `part_materials.py`: shared catalog to editable Principled/Noise/Bump material nodes.
- `update_materials.py`: refreshes native materials and MTL sidecars without rebuilding geometry.
- `robot_accessories.py`: original chassis plate and right-angle servo bracket builders.
- `../godot/make_part_defs.gd`: authoritative masses and connection-port definitions.

Every part stays below 5,000 exported triangles. Existing part envelopes and port positions
are preserved: collision boxes currently come directly from the mesh AABB, so decorative
geometry must not enlarge them. Materials distinguish plastic, rubber, brushed metal, PCB
coating and indicator LEDs. The catalog and material-only workflow are documented in
[`assets/materials/README.md`](../../assets/materials/README.md). The Godot catalog uses standard PBR
with three baked micro-normal maps. The workshop derives per-instance shader overrides from those materials.
Unused UV mappings are omitted so Boolean-generated UV differences do not create asset diffs.
Before export, vertices are rounded to OBJ's micrometre precision and collapsed triangle
fragments are removed. The geometry checker rejects degenerate triangles explicitly.

The chassis and bracket are original generic structural parts, not dimensionally accurate
reproductions of commercial products. Decorative vents, markings and electronic details on
existing parts are visual approximations; they do not add new electrical functionality.

Real-module dimensions (Uno, TT motor, 65 mm wheel, HC-SR04) and their sources are listed in `docs/ARCHITECTURE.md`.
