import json
from pathlib import Path
import re
import shutil
import struct
import subprocess
import tempfile
import unittest

from tools.ci import web_boot, web_shader_warmup
from tools.ci.web_workshop_pack import HEADER_SIZE, Pack, split_web_pack


def pack(files):
    magic = struct.pack("<4s5I", b"GDPC", 4, 4, 7, 2, 2)
    return Pack(magic.ljust(HEADER_SIZE, b"\0"), files).encode()


def icu(items):
    """An ICU common data package in the layout Godot ships (format 1, little endian)."""
    header = struct.pack("<HBBHHBBBB4s4B4B", 32, 0xDA, 0x27, 20, 0, 0, 0, 2, 0, b"CmnD", 1, 0, 0, 0, 3, 0, 0, 0)
    header = header.ljust(32, b"\0")
    names = b"".join(name + b"\0" for name, _ in items)
    cursor = 4 + 8 * len(items) + len(names)
    cursor += -(len(header) + cursor) % 16
    table, body, name_offset = b"", b"", 4 + 8 * len(items)
    for name, contents in items:
        table += struct.pack("<II", name_offset, cursor + len(body))
        name_offset += len(name) + 1
        body += contents + b"\0" * (-len(contents) % 16)
    toc = struct.pack("<I", len(items)) + table + names
    return header + toc.ljust(cursor, b"\0") + body


def write(root, name, text=""):
    path = root / name
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text, encoding="utf-8", newline="\n")


PO = '''msgid ""
msgstr ""
"Language: ko\\n"

msgid "Play stages"
msgstr "스테이지"

msgid "Wire the motor"
msgstr "모터 배선"
'''


class WebPackTest(unittest.TestCase):
    def project(self, root):
        write(root, "project.godot", 'run/main_scene="res://scenes/app.tscn"\n[autoload]\n'
              'Language="*res://src/ui/ssok_locale.gd"\n[editor_plugins]\nenabled=PackedStringArray("res://addons/x/plugin.cfg")\n'
              '[internationalization]\nlocale/translations=PackedStringArray("res://assets/locales/ko.po")\n')
        for scene, script in (("scenes/app.tscn", "scenes/app.gd"), ("scenes/screens/title.tscn", "src/title.gd"),
                              ("scenes/screens/loading.tscn", "src/title.gd")):
            write(root, scene, f'[ext_resource type="Script" path="res://{script}" id="1"]\n')
        write(root, "scenes/app.gd", 'const WORKSHOP := "res://scenes/main.tscn"\nvar logo = load("res://assets/branding/ssok.png")\n')
        write(root, "src/title.gd", 'class_name Title\n# Workshop is only a comment here\nvar a = Kit.button("Play stages", "flag")\n')
        write(root, "src/kit.gd", "class_name Kit\n")
        write(root, "src/ui/ssok_locale.gd", "class_name SsokLocale\n")
        for name in web_boot.BOOT_EXTRA_SCRIPTS:
            write(root, name, "extends Node\n")
        write(root, "src/workshop.gd", 'class_name Workshop\nvar t = "Wire the motor"\nvar k = Kit\n')
        write(root, "scenes/main.tscn", '[ext_resource type="Script" path="res://scenes/main.gd" id="1"]\n')
        write(root, "scenes/main.gd", "extends Node3D\nvar w = Workshop\n")
        write(root, "scenes/screens/stage_select.tscn", '[ext_resource type="Script" path="res://src/stages.gd" id="1"]\n')
        write(root, "src/stages.gd", 'class_name Stages\nvar k = Kit\nvar l = Lesson\n')
        write(root, "src/lesson.gd", "class_name Lesson\n")
        write(root, "assets/locales/ko.po", PO)
        for name in ("assets/branding/ssok.png", "assets/icons/lucide/flag.svg", "assets/icons/lucide/cog.svg",
                     *web_boot.BOOT_ASSETS, *(web_boot.BOOT_FONTS + font for font in web_boot.SUBSET_FONTS),
                     *(web_boot.FONTS + font for font in web_boot.SUBSET_FONTS)):
            write(root, name)

    def exported(self, root):
        """The entries Godot writes for the project above."""
        files = {"project.binary": b"project", ".godot/uid_cache.bin": b"uids",
                 web_boot.ICU: icu([(b"icudt78l/brkitr/cjdict.dict", b"d" * 40), (b"icudt78l/brkitr/line.brk", b"rules"),
                                    (b"icudt78l/nfkc.nrm", b"normalization")]),
                 "assets/meshes/robot.res": b"geometry", ".godot/imported/robot.obj-1.mesh": b"mesh"}
        for path in sorted(root.rglob("*")):
            name = path.relative_to(root).as_posix()
            if not path.is_file() or name == "project.godot":
                continue
            if name.endswith(".gd"):
                files[name + ".remap"] = f'[remap]\n\npath="res://{name}c"\n'.encode()
                files[name + "c"] = b"tokens:" + name.encode()
            elif name.endswith(".tscn"):
                files[name + ".remap"] = f'[remap]\n\npath="res://.godot/exported/1/{path.stem}.scn"\n'.encode()
                files[f".godot/exported/1/{path.stem}.scn"] = b"scene:" + name.encode()
            elif name.endswith(".po"):
                files[name] = path.read_bytes()
            else:
                target = ".godot/imported/" + name.replace("/", "-") + ".data"
                files[name + ".import"] = f'[remap]\n\nimporter="x"\npath="res://{target}"\n'.encode()
                files[target] = b"imported:" + name.encode()
        return files

    def test_title_files_stay_and_everything_else_is_deferred(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary) / "project"
            folder = Path(temporary) / "web"
            folder.mkdir()
            self.project(root)
            files = self.exported(root)
            (folder / "index.pck").write_bytes(pack(files))
            (folder / "index.html").write_text('<head></head>\n<canvas id="canvas"></canvas>\n<script src="index.js"></script>\n'
                '<script>\nconst GODOT_CONFIG = {"fileSizes":{"index.pck":999,"index.wasm":100}};\n'
                'const engine = new Engine(GODOT_CONFIG);\n'
                'const missing = Engine.getMissingFeatures({threads: GODOT_THREADS_ENABLED});\n'
                "engine.startGame({'onProgress': function (current, total) {}});\n</script>", encoding="utf-8")
            manifest = Path(temporary) / "web_shaders.json"
            manifest.write_bytes(web_shader_warmup.serialized(web_shader_warmup.encode(
                [{"shaders": [[35633, "#version 300 es\nvoid main() {}"]], "attribs": [], "tf": None}])))
            content_path, workshop_path = split_web_pack(folder, root, manifest)
            boot = Pack.parse((folder / "index.pck").read_bytes()).files
            content = Pack.parse(content_path.read_bytes()).files
            workshop = Pack.parse(workshop_path.read_bytes()).files

            self.assertEqual(workshop.keys(), {"assets/meshes/robot.res", ".godot/imported/robot.obj-1.mesh"})
            # The title names Kit; nothing it loads names the workshop script or the main scene.
            for name in ("scenes/app.gdc", "src/title.gdc", "src/kit.gdc", "src/ui/ssok_locale.gdc",
                         "src/ui/browser_route_evidence.gdc", ".godot/exported/1/title.scn",
                         "assets/icons/lucide/flag.svg.import", "assets/branding/ssok.png.import",
                         "assets/fonts/boot/Pretendard-Regular.otf.import", ".godot/uid_cache.bin"):
                self.assertIn(name, boot)
            for name in ("src/workshop.gdc", ".godot/exported/1/main.scn", "assets/icons/lucide/cog.svg.import",
                         "assets/fonts/Pretendard-Regular.otf.import"):
                self.assertIn(name, content)
                self.assertNotIn(name, boot)
            # The boot catalog keeps the title's message; the content pack restores the rest.
            self.assertIn("Play stages", boot["assets/locales/ko.po"].decode())
            self.assertNotIn("Wire the motor", boot["assets/locales/ko.po"].decode())
            self.assertEqual(content["assets/locales/ko.po"], files["assets/locales/ko.po"])
            self.assertNotIn(b"cjdict", boot[web_boot.ICU])
            self.assertIn(b"line.brk", boot[web_boot.ICU])
            self.assertNotIn(web_boot.ICU, content)
            # The routes' scripts compile on the title, dependencies first, without the title's own.
            self.assertEqual(content.pop(web_boot.WARM_LIST).decode().split("\n"),
                             ["res://src/lesson.gd", "res://src/stages.gd", "res://src/workshop.gd", "res://scenes/main.gd",
                              web_boot.WARM_GEOMETRY])
            untouched = {name: data for name, data in files.items() if name != web_boot.ICU}
            self.assertEqual({**boot, **content, **workshop} | {web_boot.ICU: b""}, untouched | {web_boot.ICU: b""})

            html = (folder / "index.html").read_text(encoding="utf-8")
            config = json.loads(re.search(r"GODOT_CONFIG = (\{.*\});", html)[1])
            self.assertEqual(config["fileSizes"]["index.pck"], (folder / "index.pck").stat().st_size)
            packs = json.loads(re.search(r"const packs = (\{.*\});", html)[1])
            self.assertEqual(list(packs), ["content", "workshop"])
            self.assertEqual(packs["content"], {"file": content_path.name, "size": content_path.stat().st_size})
            self.assertRegex(workshop_path.name, r"workshop-[0-9a-f]{16}\.pck")
            # The worker starts first; WebGL and audio warm up once the loader script is in.
            self.assertLess(html.index("new Worker("), html.index('<script src="index.js">'))
            self.assertLess(html.index('<script src="index.js">'), html.index("getContext('webgl2'"))
            self.assertNotIn('href="index.wasm"', html)
            self.assertIn("current += window.__ssokEngine.loaded;", html)
            self.assertIn("window.__ssokWebGL2 && 'fetch' in window", html)
            shaders = json.loads(re.search(r"const shaders = (.*);", html)[1])
            self.assertEqual(shaders, web_shader_warmup.manifest_name(manifest.read_bytes()))
            self.assertEqual((folder / shaders).read_bytes(), manifest.read_bytes())
            node = shutil.which("node")
            if node:
                # The page's own scripts have to parse; a broken escape stops the whole game.
                scripts = re.findall(r"<script>(.*?)</script>", html, re.DOTALL)
                self.assertTrue(any("window.__ssokPacks" in script for script in scripts))
                for index, script in enumerate(scripts):
                    source = Path(temporary) / f"inline-{index}.js"
                    source.write_text(script, encoding="utf-8")
                    checked = subprocess.run([node, "--check", str(source)], capture_output=True, text=True)
                    self.assertEqual(checked.returncode, 0, checked.stderr)

    def test_refuses_a_title_resource_that_was_not_exported(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary) / "project"
            self.project(root)
            files = self.exported(root)
            del files["src/kit.gdc"], files["src/kit.gd.remap"]
            with self.assertRaisesRegex(ValueError, "src/kit.gd"):
                web_boot.boot_entries(files, root)

    def test_trimmed_icu_package_keeps_the_other_items_readable(self):
        original = icu([(b"icudt78l/brkitr/cjdict.dict", b"d" * 40), (b"icudt78l/brkitr/line.brk", b"rules"),
                        (b"icudt78l/nfkc.nrm", b"normalization")])
        trimmed = web_boot.trim_icu(original)
        header, = struct.unpack_from("<H", trimmed)
        count, = struct.unpack_from("<I", trimmed, header)
        self.assertEqual(count, 2)
        items = {}
        for index in range(count):
            name_offset, data_offset = struct.unpack_from("<II", trimmed, header + 4 + 8 * index)
            name = trimmed[header + name_offset:trimmed.index(b"\0", header + name_offset)]
            self.assertEqual((header + data_offset) % 16, 0)
            items[name] = trimmed[header + data_offset:header + data_offset + 16].rstrip(b"\0")
        self.assertEqual(items, {b"icudt78l/brkitr/line.brk": b"rules", b"icudt78l/nfkc.nrm": b"normalization"})
        with self.assertRaisesRegex(ValueError, "no word dictionaries"):
            web_boot.trim_icu(trimmed)

    def test_refuses_corrupt_entry(self):
        broken = bytearray(pack({"project.binary": b"project"}))
        broken[HEADER_SIZE] ^= 1
        with self.assertRaisesRegex(ValueError, "Invalid or unsupported PCK entry"):
            Pack.parse(broken)


class ShaderManifestTest(unittest.TestCase):
    def test_round_trip_shares_lines_and_drops_repeats(self):
        common = "\n".join(f"float f{index}() {{ return {index}.0; }}" for index in range(50))
        programs = [{"shaders": [[35633, f"#version 300 es\n#define {name}\n{common}"], [35632, common]],
                     "attribs": [[0, "vertex"]], "tf": None} for name in ("A", "B", "A")]
        manifest = web_shader_warmup.encode(programs)
        self.assertEqual(len(manifest["programs"]), 2)
        self.assertEqual(len(manifest["shaders"]), 3)
        self.assertEqual(len(manifest["lines"]), 53)
        self.assertEqual(web_shader_warmup.decode(manifest), programs[:2])


class ProjectBootTest(unittest.TestCase):
    def test_title_does_not_compile_the_workshop(self):
        boot = web_boot.boot_set()
        self.assertIn("src/screens/title_screen.gd", boot.scripts)
        for name in ("scenes/main.gd", "src/runtime/run_mode.gd", "src/library/supabase_library.gd",
                     "src/screens/stage_select_screen.gd"):
            self.assertNotIn(name, boot.scripts)
        self.assertLess(len(boot.scripts), 30)

    def test_routes_compile_after_their_dependencies(self):
        order = web_boot.warm_order()
        self.assertEqual(order[-1], "scenes/main.gd")
        # The stage list compiles from the content pack alone; the workbench preloads geometry.
        marker = order.index(web_boot.WARM_GEOMETRY)
        self.assertLess(order.index("src/screens/stage_select_screen.gd"), marker)
        self.assertGreater(order.index("src/ui/workbench_surface.gd"), marker)
        self.assertFalse(set(order) & web_boot.boot_set().scripts)
        self.assertEqual(len(order), len(set(order)))

    def test_boot_fonts_cover_the_title_text(self):
        try:
            import fontTools  # noqa: F401
        except ImportError:
            self.skipTest("fontTools is not installed")
        self.assertEqual(web_boot.missing_glyphs(), {})


if __name__ == "__main__":
    unittest.main()
