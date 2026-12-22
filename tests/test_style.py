# SPDX-License-Identifier: GPL-3.0-or-later
import json
import re
import unittest
from pathlib import Path

root = Path(__file__).resolve().parents[1]
style = root / "components/pacos-style"
union = Path("/usr/share/union/styles/breeze/contents")


class StyleTest(unittest.TestCase):
    def test_package(self):
        self.assertEqual(json.loads((style / "metadata.json").read_text())["input-type"], "css")
        for path in (style / "contents/css").glob("*.css"):
            text = path.read_text()
            self.assertEqual(text.count("{"), text.count("}"), path)

    @unittest.skipUnless(union.is_dir(), "Union is not installed")
    def test_files_and_variables_exist(self):
        text = "".join(path.read_text() for path in (style / "contents/css").glob("*.css"))
        breeze = "".join(path.read_text() for path in (union / "css").glob("*.css"))
        for path in re.findall(r'"(/usr/share/[^"]+)"', text):
            self.assertTrue(Path(path).is_file(), path)
        defined = set(re.findall(r"^\s*(--[\w-]+):", text + breeze, re.M))
        self.assertLessEqual(set(re.findall(r"var\((--[\w-]+)\)", text)), defined)

    def test_global_themes_leave_the_application_style_alone(self):
        for package in ("local.pacos.desktop", "local.pacos.light.desktop"):
            self.assertNotIn("widgetStyle", (root / package / "contents/defaults").read_text())


if __name__ == "__main__":
    unittest.main()
