# SPDX-License-Identifier: GPL-3.0-or-later
import configparser
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

root = Path(__file__).resolve().parents[1]
breeze = Path("/usr/share/color-schemes")


def read(path):
    parser = configparser.RawConfigParser(strict=False)
    parser.optionxform = str
    parser.read(path, encoding="utf-8")
    return parser


def luminance(colour):
    channels = [int(c) / 255 for c in colour.split(",")]
    channels = [c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in channels]
    return 0.2126 * channels[0] + 0.7152 * channels[1] + 0.0722 * channels[2]


def contrast(a, b):
    high, low = sorted((luminance(a), luminance(b)), reverse=True)
    return (high + 0.05) / (low + 0.05)


@unittest.skipUnless((breeze / "BreezeDark.colors").is_file(), "Breeze is not installed")
class ColorsTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.directory = tempfile.TemporaryDirectory()
        cls.addClassCleanup(cls.directory.cleanup)
        subprocess.run(
            [sys.executable, root / "components/pacos-colors/build.py", breeze, cls.directory.name], check=True
        )
        cls.schemes = {
            name: (read(Path(cls.directory.name) / f"PacOS{name}.colors"), read(breeze / f"Breeze{name}.colors"))
            for name in ("Dark", "Light")
        }

    def test_only_blues_and_selection_text_change(self):
        for name, (pacos, original) in self.schemes.items():
            self.assertEqual(pacos.sections(), original.sections())
            for section in original.sections():
                if section == "General":
                    continue
                for key, value in original[section].items():
                    with self.subTest(name, section=section, key=key):
                        new = pacos[section][key]
                        if section == "Colors:Selection" or value in ("61,174,233", "30,87,116", "163,212,250"):
                            self.assertNotEqual(new, "61,174,233")
                        else:
                            self.assertEqual(new, value)

    def test_text_is_readable(self):
        for name, (pacos, _) in self.schemes.items():
            selection = pacos["Colors:Selection"]
            for key, value in selection.items():
                if key.startswith("Foreground"):
                    with self.subTest(name, key=key):
                        minimum = 4.5 if key in ("ForegroundNormal", "ForegroundActive") else 3
                        self.assertGreaterEqual(contrast(value, selection["BackgroundNormal"]), minimum)
            for section in pacos.sections():
                if section.startswith("Colors:"):
                    with self.subTest(name, section=section):
                        colours = pacos[section]
                        self.assertGreaterEqual(contrast(colours["ForegroundActive"], colours["BackgroundNormal"]), 4)

    def test_global_themes_use_the_schemes(self):
        for name, package in (("Dark", "local.pacos.desktop"), ("Light", "local.pacos.light.desktop")):
            pacos, _ = self.schemes[name]
            self.assertEqual(pacos["General"]["ColorScheme"], f"PacOS{name}")
            self.assertEqual(pacos["General"]["Name"], f"PacOS {name}")
            defaults = (root / package / "contents/defaults").read_text()
            self.assertIn(f"\nColorScheme=PacOS{name}\n", defaults)


if __name__ == "__main__":
    unittest.main()
