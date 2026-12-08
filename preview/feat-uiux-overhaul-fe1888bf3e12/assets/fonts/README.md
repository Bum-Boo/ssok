# Bundled SSOK UI fonts

| File | Content and fallback |
|---|---|
| Pretendard-Regular.otf | Pretendard 1.3.9, all 11,172 modern Hangul syllables, Latin, UI symbols and standalone jamo carried forward from Noto. Falls back to Ssok CJK. |
| Pretendard-Medium.otf and Pretendard-Bold.otf | Pretendard 1.3.9, KS X 1001 Hangul plus all Hangul syllables in tracked source and catalogs. Fall back to Regular. |
| SsokCJK-Regular.otf | Han, kana and CJK punctuation from the previous Noto Sans CJK 2.004 derivative. OpenType `locl` retains regional forms. |
| JetBrainsMono-Regular.ttf | JetBrains Mono 2.304, ASCII and Latin-1. Falls back to the UI stack for localized code comments. |

The Pretendard-derived faces have the internal family name **Ssok UI** under the source's Reserved Font Name clause. All faces carry their OFL 1.1 notices. See [Pretendard](Pretendard-OFL.txt), [JetBrains Mono](JetBrainsMono-OFL.txt) and [Noto](OFL.txt). Godot imports the fonts with Light hinting, automatic subpixel positioning, MSDF disabled, compression enabled and system fallback disabled.

## Pinned sources

| Source | SHA-256 |
|---|---|
| [Pretendard 1.3.9 official release archive](https://github.com/orioncactus/pretendard/releases/download/v1.3.9/Pretendard-1.3.9.zip) | `04be351a74d6bf7d60c480a3087e51d185485d35a52023142af1df19eb8c428a` |
| [JetBrains Mono 2.304 official release archive](https://github.com/JetBrains/JetBrainsMono/releases/download/v2.304/JetBrainsMono-2.304.zip) | `6f6376c6ed2960ea8a963cd7387ec9d76e3f629125bc33d1fdcd7eb7012f7bbf` |
| `ca3caaec889fa987bed2f8d8a50bd56d6647326b:assets/fonts/SsokSans-Regular.otf` | `009aeba952917c892442403e065508c8d2a67a0c8d5f18eaf10d145f0bc2f87d` |

Save the release archives as `build/pretendard.zip` and `build/jetbrains.zip`. The extraction below preserves binary bytes on both Windows and Unix. The original single-face CJK regeneration tool remains available as `tools/fonts/subset_cjk.py`.

```sh
python -m pip install fonttools==4.65.0
python -c "from pathlib import Path; import subprocess; Path('build/SsokSans-Regular.otf').write_bytes(subprocess.check_output(['git', 'show', 'ca3caaec889fa987bed2f8d8a50bd56d6647326b:assets/fonts/SsokSans-Regular.otf']))"
python tools/fonts/subset_ui.py --pretendard build/pretendard.zip --jetbrains build/jetbrains.zip --cjk build/SsokSans-Regular.otf
godot --headless --path . --import --quit
godot --headless --path . --script tests/font_coverage_check.gd
```

The generator reports raw file sizes and standalone zlib level-9 sizes. Rebuild from a clean source tree to reproduce the current repository character inventory. The Godot audit checks catalog glyphs, face weights and the raw budget. The release pack audit checks that all five imports are present.
