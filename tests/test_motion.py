# SPDX-License-Identifier: GPL-3.0-or-later
import json
import re
import unittest
from pathlib import Path

root = Path(__file__).resolve().parents[1]
kwin = Path("/usr/share/kwin/effects")
# Each PacOS effect with the one of KWin whose place it takes.
effects = {"pacos-motion": "scale", "pacos-genie": "squash"}


def metadata(folder):
    return json.loads((folder / "metadata.json").read_text(encoding="utf-8"))


def script(name):
    return (root / "components" / name / "contents/code/main.js").read_text(encoding="utf-8")


class MotionTest(unittest.TestCase):
    def test_only_who_chooses_them_gets_them(self):
        for name in effects:
            plugin = metadata(root / "components" / name)["KPlugin"]
            self.assertEqual(plugin["Id"], name)
            self.assertFalse(plugin["EnabledByDefault"])

    @unittest.skipUnless((kwin / "scale").is_dir(), "KWin's effects are not installed")
    def test_they_take_the_place_of_the_effects_of_kwin(self):
        for name, other in effects.items():
            ours, theirs = metadata(root / "components" / name), metadata(kwin / other)
            for key in "X-KWin-Exclusive-Category", "X-Plasma-API", "KPackageStructure":
                self.assertEqual(ours[key], theirs[key])
            self.assertEqual(ours["KPlugin"]["Category"], theirs["KPlugin"]["Category"])

    def test_windows_are_solid_before_they_stop(self):
        opening = re.findall(r"open: \{ from: ([\d.]+), time: (\d+), .*fade: (\d+) \}", script("pacos-motion"))
        self.assertEqual(len(opening), 2)
        for start, time, fade in opening:
            self.assertLess(float(start), 1)
            self.assertLess(int(fade), int(time) / 2)

    def test_the_genie_gives_its_shader_every_number(self):
        shaders = root / "components/pacos-genie/contents/shaders"
        # KWin finds the _core file only beside one without it.
        self.assertTrue((shaders / "genie.frag").is_file())
        needed = set(re.findall(r"^uniform float (\w+);", (shaders / "genie_core.frag").read_text(), re.M))
        code = script("pacos-genie")
        parts = re.search(r"parts: \{(.*?)\n        \}", code, re.S).group(1)
        given = set(re.findall(r"^ +(\w+):", parts, re.M)) | set(re.findall(r'uniform: "(\w+)"', code))
        self.assertEqual(needed, given)

    def test_the_uninstaller_undoes_what_the_installer_sets(self):
        install, uninstall = ((root / name).read_text() for name in ("install.sh", "uninstall.sh"))
        off = re.search(r'for effect in ([\w ]+); do\n +kwriteconfig6 .*"\$\{effect\}Enabled" false', install).group(1)
        back = re.findall(r'for effect in ([\w ]+); do reset_if kwinrc Plugins "\$\{effect\}Enabled" false; done', uninstall)
        self.assertEqual(off.split(), " ".join(back).split())
        on = re.search(r'for effect in ([\w -]+); do\n +kwriteconfig6 .*"\$\{effect\}Enabled" true', install).group(1)
        self.assertEqual(on.split(), list(effects))
        for name, other in effects.items():
            self.assertRegex(uninstall, rf"for plugin in .*\b{name}\b.*; do")
            self.assertIn(f"loadEffect {other}\n", uninstall)


if __name__ == "__main__":
    unittest.main()
