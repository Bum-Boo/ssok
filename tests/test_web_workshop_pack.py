import json
from pathlib import Path
import re
import struct
import tempfile
import unittest

from tools.ci.web_workshop_pack import HEADER_SIZE, Pack, split_web_pack


def pack(files):
    magic = struct.pack("<4s5I", b"GDPC", 4, 4, 7, 2, 2)
    return Pack(magic.ljust(HEADER_SIZE, b"\0"), files).encode()


class WorkshopPackTest(unittest.TestCase):
    def test_split_keeps_exact_bytes_and_writes_loader(self):
        with tempfile.TemporaryDirectory() as temporary:
            directory = Path(temporary)
            files = {"project.binary": b"project", "assets/meshes/robot.res": b"geometry",
                     ".godot/imported/robot.mesh": b"mesh", "scenes/app.gdc": b"script"}
            (directory / "index.pck").write_bytes(pack(files))
            (directory / "index.html").write_text('<head></head>\n'
                'const GODOT_CONFIG = {"fileSizes":{"index.pck":999,"index.wasm":100}};\n'
                'const engine = new Engine(GODOT_CONFIG);', encoding="utf-8")
            workshop = split_web_pack(directory)
            initial = Pack.parse((directory / "index.pck").read_bytes()).files
            deferred = Pack.parse(workshop.read_bytes()).files
            self.assertEqual(deferred.keys(), {"assets/meshes/robot.res", ".godot/imported/robot.mesh"})
            self.assertTrue(initial.keys().isdisjoint(deferred))
            self.assertEqual(initial | deferred, files)
            self.assertRegex(workshop.name, r"workshop-[0-9a-f]{16}\.pck")
            html = (directory / "index.html").read_text(encoding="utf-8")
            config = json.loads(re.search(r"GODOT_CONFIG = (\{.*\});", html)[1])
            self.assertEqual(config["fileSizes"]["index.pck"], (directory / "index.pck").stat().st_size)
            self.assertIn(workshop.name, html)

    def test_refuses_corrupt_entry(self):
        broken = bytearray(pack({"project.binary": b"project"}))
        broken[HEADER_SIZE] ^= 1
        with self.assertRaisesRegex(ValueError, "Invalid or unsupported PCK entry"):
            Pack.parse(broken)


if __name__ == "__main__":
    unittest.main()
