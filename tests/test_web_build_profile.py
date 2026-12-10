import json
from pathlib import Path
import tempfile
import unittest

from tools.ci import web_build_profile
from tools.ci.build_web_template import FLAGS, PROFILE


class WebBuildProfileTest(unittest.TestCase):
    def test_project_names_no_class_the_web_template_leaves_out(self):
        self.assertEqual(web_build_profile.check(), {})

    def test_reports_the_file_that_names_a_left_out_class(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            (root / "src").mkdir()
            (root / "src/effect.gd").write_text('var a := GPUParticles3D.new()\n# TileMap in a comment\n'
                                              'var b = ClassDB.instantiate("ColorPicker")\n', encoding="utf-8")
            profile = root / "web.build"
            profile.write_text(json.dumps({"disabled_classes": ["GPUParticles3D", "TileMap", "ColorPicker", "Decal"]}))
            self.assertEqual(web_build_profile.check(root, profile),
                             {"ColorPicker": "src/effect.gd", "GPUParticles3D": "src/effect.gd"})

    def test_keeps_classes_reachable_from_named_ones(self):
        api = {"classes": [
            {"name": "Object", "api_type": "core"},
            {"name": "RefCounted", "inherits": "Object", "api_type": "core"},
            {"name": "Node", "inherits": "Object", "api_type": "core",
             "methods": [{"name": "create_tween", "return_value": {"type": "Tween"}}]},
            {"name": "Tween", "inherits": "RefCounted", "api_type": "core",
             "methods": [{"name": "tween_property", "return_value": {"type": "PropertyTweener"}}]},
            {"name": "Tweener", "inherits": "RefCounted", "api_type": "core"},
            {"name": "PropertyTweener", "inherits": "Tweener", "api_type": "core"},
            {"name": "Resource", "inherits": "RefCounted", "api_type": "core"},
            {"name": "StyleBox", "inherits": "Resource", "api_type": "core"},
            {"name": "StyleBoxLine", "inherits": "StyleBox", "api_type": "core"},
            {"name": "TileSet", "inherits": "Resource", "api_type": "core"},
            {"name": "TileMap", "inherits": "Node", "api_type": "core",
             "properties": [{"name": "tile_set", "type": "TileSet"}]},
            {"name": "Mutex", "inherits": "RefCounted", "api_type": "core"},
            {"name": "EditorPlugin", "inherits": "Node", "api_type": "editor"},
        ]}
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            (root / "main.gd").write_text("extends Node\n", encoding="utf-8")
            # Tween types follow from Node's API; theme style boxes reach scripts unnamed.
            self.assertEqual(web_build_profile.disabled_classes(api, root), ["TileMap", "TileSet"])

    def test_template_build_uses_the_profile(self):
        self.assertTrue(PROFILE.is_file())
        self.assertIn("disable_physics_2d=yes", FLAGS)


if __name__ == "__main__":
    unittest.main()
