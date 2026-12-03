# Third-party notices and design references

The repository's own license statement does not replace the licenses below. The exported
applications include the corresponding license files in their `licenses/` directory.

| Component | Use | License and notice |
|---|---|---|
| [Godot Engine 4.7.2](https://github.com/godotengine/godot/releases/tag/4.7.2-stable) | Runtime distributed in the desktop executable and WebAssembly build | MIT; `licenses/Godot-LICENSE.txt`. Godot's bundled dependencies and their notices are in `licenses/Godot-COPYRIGHT.txt`. |
| [Pretendard 1.3.9](https://github.com/orioncactus/pretendard/releases/tag/v1.3.9) | UI Regular, Medium and Bold subsets under the family name Ssok UI | SIL Open Font License 1.1; `licenses/Pretendard-OFL.txt`. Source copy: `assets/fonts/Pretendard-OFL.txt`. |
| [JetBrains Mono 2.304](https://github.com/JetBrains/JetBrainsMono/releases/tag/v2.304) | Code editor monospace subset | SIL Open Font License 1.1; `licenses/JetBrainsMono-OFL.txt`. Source copy: `assets/fonts/JetBrainsMono-OFL.txt`. |
| [Noto Sans CJK](https://github.com/notofonts/noto-cjk), regular collection version 2.004 | Ssok CJK fallback with regional Han and kana, and standalone jamo in Ssok UI Regular | SIL Open Font License 1.1; `licenses/Noto-OFL.txt`. Source copy: `assets/fonts/OFL.txt`. |
| [Lucide](https://github.com/lucide-icons/lucide/tree/58ef6830c6fdf6374b751ab28b147a921bd31b34) | SVG interface icons | ISC with inherited Feather MIT notices; `licenses/Lucide-LICENSE.txt`. Source copy: `assets/icons/lucide/LICENSE`. SVG stroke color and width are adapted for Godot. |
| [Godot State Charts](https://github.com/derkork/godot-statecharts/tree/76d226a3efac66a72aea825382b320c94808f409) | Flag mission state transitions; GDScript addon without optional C# wrappers or demo assets | MIT; `licenses/Godot-State-Charts-LICENSE.txt`. Source copy: `addons/godot_state_charts/LICENSE`. |
| [Beehave](https://github.com/bitbrain/beehave/tree/fe589153fa780a3f88989578ceb5f539afffb7c2) | Flag task sequence and observed completion; Godot addon | MIT; `licenses/Beehave-LICENSE.txt`. Source copy: `addons/beehave/LICENSE`. Local debugger changes guard inactive sessions and inherit graph node title weight from the editor theme. |
| [Kenney Interface Sounds](https://kenney.nl/assets/interface-sounds) | Select, snap and observed success feedback | CC0 1.0; `licenses/Kenney-Interface-Sounds-LICENSE.txt`. Only three OGG clips are included; `assets/kenney/SOURCE.json` records the archive and file hashes. |

The Godot notice files are verbatim copies from the pinned engine tag and are kept under
`tools/release/licenses/`. The build copies notices beside both downloadable applications and
the hosted Web files. Fonts and icons keep their licenses in the source tree as well.

## SimReady 3D models

The following derivatives use the [Creative Commons Attribution 4.0 International license](https://creativecommons.org/licenses/by/4.0/).
The legal text ships in `licenses/CC-BY-4.0.txt`. The attributions also apply to pictures of these models, including the contact button's tray picture.

| SSOK use | Creator, dataset and HF revision | Original file | Changes |
|---|---|---|---|
| `kit_contact_button` front switch | [Atech ApS](https://atech.dev/), [atechdev/simready-assets](https://huggingface.co/datasets/atechdev/simready-assets) at `3404e3eb601f188a64147f826cecf0ccb921e5c6` | [15_atech_button/gltf/atech_button.glb](https://huggingface.co/datasets/atechdev/simready-assets/blob/3404e3eb601f188a64147f826cecf0ccb921e5c6/15_atech_button/gltf/atech_button.glb) | Retained and simplified the case, lid and plunger. Fitted them to the existing 16 × 16 × 10 mm front contact, centered at (0, 0, 12) mm facing +Z. Added a socket on SSOK's drilled mount. Rebound the three surfaces to opaque graphite, steel and teal. |
| Workbench adjustable wrench | NVIDIA SimReady, converted by [CodePawl](https://huggingface.co/datasets/codepawl/simready-glb) at `d529a9403ea062d57b3c0c5d7c01473b0db0beef` | [engine/handTool_wrench_adjustable_a01/handTool_wrench_adjustable_a01.glb](https://huggingface.co/datasets/codepawl/simready-glb/blob/d529a9403ea062d57b3c0c5d7c01473b0db0beef/engine/handTool_wrench_adjustable_a01/handTool_wrench_adjustable_a01.glb) | Baked the assembled jaw, adjuster and body into one static mesh. Kept metre scale, centered the footprint and lowered its origin to the resting face. Reduced the triangle count and replaced the source textures and materials with SSOK's shared steel finish. |
| Two loose M4 nuts | NVIDIA SimReady, converted by [CodePawl](https://huggingface.co/datasets/codepawl/simready-glb) at `d529a9403ea062d57b3c0c5d7c01473b0db0beef` | [engine/factory_nut_m4_loose/factory_nut_m4_loose.glb](https://huggingface.co/datasets/codepawl/simready-glb/blob/d529a9403ea062d57b3c0c5d7c01473b0db0beef/engine/factory_nut_m4_loose/factory_nut_m4_loose.glb) | Simplified the visible geometry at metre scale, centered the footprint and placed the origin on the bottom face. Both instances reuse one steel mesh. |

The two desk models come from [NVIDIA's original SimReady dataset](https://huggingface.co/datasets/nvidia/simready-assets). SSOK imports only their visual geometry.

## Procedural models and design references

SSOK's procedural models are generated by the Blender and Godot authoring tools. Editable Blender source and
catalog definitions are included in this repository. The construction kit uses ssok's own
virtual dimensions. It is not a certified commercial construction-kit or hardware interface.

The earlier educational modules cite these dimensional or layout references:

- [Arduino Uno R3 A000066 datasheet](https://docs.arduino.cc/resources/datasheets/A000066-datasheet.pdf):
  board dimensions and header/pin placement used by the procedural Uno representation.
- [Otto DIY](https://www.ottodiy.com/) ([upstream library](https://github.com/OttoDIY/OttoDIYLib)):
  the four-servo educational biped layout and
  shell proportions are described as references in `make_parts.py` and `make_part_defs.gd`.
  Those generators build primitive geometry sized to ssok's servos; they do not import Otto STLs
  or bundle the Arduino library. Upstream software is GPL-3.0; its resource documentation also
  identifies CC-BY-SA 4.0. The reference is attribution, not a relicensing of upstream material.
- [Adafruit TT motor](https://www.adafruit.com/product/3777) and the dimensional references in
  [the architecture document](https://github.com/Bum-Boo/ssok/blob/main/docs/ARCHITECTURE.md): simplified motor, wheel and sensor dimensions.

These product names identify references; they do not imply sponsorship, affiliation, certification
or that this simulator includes the manufacturers' firmware. The source generators and architecture
document preserve the detailed reference notes. No MeArm model or EEZYbotARM asset is included.

## Developer-only dependencies

The Python MCP/API bridge, MuJoCo/NumPy training tools and Playwright browser verifier are installed
from their pinned dependency files. They are not bundled into the ssok application pack. Their
own package distributions carry their respective licenses; Godot exports do not embed them.

## Windows installer

The Windows setup/uninstaller is generated with NSIS 3. Its runtime and plug-in notices
(including zlib and LZMA distribution exceptions) are bundled in `licenses/NSIS-COPYRIGHT.txt`.
The compiler is build tooling; this does not change the reserved rights of ssok.
