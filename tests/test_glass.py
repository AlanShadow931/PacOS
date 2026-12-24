# SPDX-License-Identifier: GPL-3.0-or-later
import gzip
import re
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from xml.etree import ElementTree

root = Path(__file__).resolve().parents[1]
breeze = Path("/usr/share/plasma/desktoptheme/default")


def frames(path):
    """The parts of each prefix in a frame image."""
    parts = {}
    for element in ElementTree.fromstring(gzip.decompress(path.read_bytes())).iter():
        match = re.fullmatch(r"(normal|hover|selected|selected\+hover)-(\w+)", element.get("id", ""))
        if match:
            parts.setdefault(match[1], set()).add(match[2])
    return parts


@unittest.skipUnless((breeze / "widgets/viewitem.svgz").is_file(), "Breeze is not installed")
class GlassTest(unittest.TestCase):
    def test_highlight_has_every_part_breeze_has(self):
        with tempfile.TemporaryDirectory() as directory:
            subprocess.run([sys.executable, root / "components/pacos-glass/build.py", breeze, directory], check=True)
            self.assertEqual(
                frames(Path(directory) / "widgets/viewitem.svgz"), frames(breeze / "widgets/viewitem.svgz")
            )


if __name__ == "__main__":
    unittest.main()
