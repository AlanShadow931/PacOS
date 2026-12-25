# SPDX-License-Identifier: GPL-3.0-or-later
import re
import subprocess
import sys
import tempfile
import unittest
import xml.etree.ElementTree as ET
from pathlib import Path

root = Path(__file__).resolve().parents[1]
icons = root / "components/pacos-icons"
breeze = Path("/usr/share/icons")
kinds = "apps", "places", "mimetypes"


def build(source, out):
    subprocess.run([sys.executable, icons / "build.py", source, out], check=True, stdout=subprocess.DEVNULL)


def folders(theme):
    index = (theme / "index.theme").read_text(encoding="utf-8")
    listed = re.findall(r"^(?:Scaled)?Directories=(.*)$", index, re.M)
    return [path for line in listed for path in line.split(",")], re.findall(r"^\[(?!Icon Theme)(.+)\]$", index, re.M)


class IconsTest(unittest.TestCase):
    def test_files_are_what_the_script_draws(self):
        with tempfile.TemporaryDirectory() as out:
            subprocess.run([sys.executable, root / "scripts/draw-icons.py", out], check=True, stdout=subprocess.DEVNULL)
            for kind in kinds:
                drawn = {f.name: f.read_text() for f in (Path(out) / kind).iterdir()}
                kept = {f.name: f.read_text() for f in (icons / kind).iterdir()}
                self.assertEqual(drawn, kept)
        launchpad = root / "components/local.pacos.dock/contents/images/launchpad.svg"
        self.assertEqual(launchpad.read_text(), (icons / "apps/pacos-launchpad.svg").read_text())

    def test_icons_are_flat(self):
        for file in icons.glob("*/*.svg"):
            with self.subTest(file.name):
                for part in ET.parse(file).getroot():
                    self.assertEqual(part.tag, "{http://www.w3.org/2000/svg}path")
                    self.assertRegex(part.get("fill"), "^(none|#[0-9a-f]{6})$")
                    self.assertRegex(part.get("stroke", "#000000"), "^#[0-9a-f]{6}$")
                    self.assertNotIn("opacity", " ".join(part.keys()))

    def test_the_dock_draws_the_same_plate(self):
        code = (root / "components/pacos-dock/src/iconplates.cpp").read_text()
        values = re.search(r"Grid = (\d+), Edge = (\d+), .*Corner = (\d+), Control = ([\d.]+);", code)
        grid, edge, corner, control = map(float, values.groups())
        plate = re.search(r'<path d="([^"]+)"', (icons / "apps/kate.svg").read_text()).group(1)
        numbers = list(map(float, re.findall(r"[\d.]+", plate)))
        # Its first side and corner: M x y H x C x y, x y, x y.
        far = grid - edge
        self.assertEqual(numbers[:9], [edge + corner, edge, far - corner,
                                       round(far - control, 2), edge, far, round(edge + control, 2), far, edge + corner])

    def test_breeze_keeps_its_special_icons(self):
        with tempfile.TemporaryDirectory() as folder:
            source, out = Path(folder) / "in", Path(folder) / "out"
            for name in "breeze", "breeze-dark":
                (source / name / "places/22").mkdir(parents=True)
                for icon in "folder", "folder-new", "folder-new-later", "network", "user-trash-symbolic":
                    (source / name / f"places/22/{icon}.svg").write_text("<svg/>")
                (source / name / "index.theme").write_text(
                    "[Icon Theme]\nName=x\nDirectories=places/22\n\n[places/22]\nSize=22\nContext=Places\nType=Fixed\n")
            build(source, out)
            for theme, base in ("PacOS-Dark", "breeze-dark"), ("PacOS-Light", "breeze"):
                linked = out / theme / "breeze/places/22"
                self.assertEqual(sorted(f.stem for f in linked.iterdir()), ["folder-new", "folder-new-later", "user-trash-symbolic"])
                self.assertEqual((linked / "folder-new.svg").readlink(), source / base / "places/22/folder-new.svg")
                self.assertIn(f"Inherits={base},hicolor", (out / theme / "index.theme").read_text())
                self.assertTrue((out / theme / "places/folder.svg").is_file())
                listed, described = folders(out / theme)
                self.assertEqual(listed, described)

    def test_the_global_themes_use_them(self):
        for package, theme in ("local.pacos.desktop", "PacOS-Dark"), ("local.pacos.light.desktop", "PacOS-Light"):
            defaults = (root / package / "contents/defaults").read_text()
            self.assertIn(f"[kdeglobals][Icons]\nTheme={theme}\n", defaults)
            self.assertIn(f"    {theme}) change_icons ", (root / "uninstall.sh").read_text())

    @unittest.skipUnless((breeze / "breeze-dark/index.theme").is_file(), "Breeze icons are not installed")
    def test_themes_from_the_installed_breeze(self):
        with tempfile.TemporaryDirectory() as out:
            build(breeze, out)
            for theme in "PacOS-Dark", "PacOS-Light":
                path = Path(out) / theme
                self.assertEqual([f for f in path.rglob("*") if not f.exists()], [])
                listed, described = folders(path)
                self.assertEqual(sorted(listed), sorted(described))
                self.assertTrue(all((path / f).is_dir() for f in listed))
                self.assertTrue(any(path.glob("breeze/*/*/preferences-system-bluetooth.svg")))


if __name__ == "__main__":
    unittest.main()
