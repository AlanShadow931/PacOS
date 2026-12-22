# SPDX-License-Identifier: GPL-3.0-or-later
import json
import os
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

module = Path(__file__).resolve().parents[1] / "components/pacos-dock/qml/magnify.mjs"
qml = shutil.which("qml6") or shutil.which("qml", path="/usr/lib/qt6/bin")

# Every icon size for the pointer going over the plate, for a few row lengths.
script = """
import QtQml
import "%s" as Magnify
QtObject {
    Component.onCompleted: {
        const rows = [3, 8, 20].map(n => {
            const centers = Array.from({length: n}, (_, i) => i * 55 + 24), width = n * 55 - 7
            const sizes = p => Magnify.iconSizes(centers, width, 48, 80, 121, p, 1)
            const open = width + sizes(0).reduce((a, v) => a + v - 48, 0)
            const steps = []
            for (let p = -open / 2; p <= open / 2; p += 2) steps.push(sizes(p))
            return {rest: Magnify.iconSizes(centers, width, 48, 80, 121, 0, 0), steps: steps}
        })
        console.log("RESULT" + JSON.stringify(rows))
        Qt.quit()
    }
}
"""


@unittest.skipUnless(qml, "Qt's qml tool is not installed")
class MagnifyTest(unittest.TestCase):
    def test_plate_width_does_not_follow_the_pointer(self):
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder) / "test.qml"
            path.write_text(script % module.as_uri())
            result = subprocess.run([qml, path], capture_output=True, text=True, timeout=60, env={
                **os.environ, "QT_QPA_PLATFORM": "offscreen", "QT_FORCE_STDERR_LOGGING": "1"})
        line = next((x for x in result.stderr.splitlines() if "RESULT" in x), None)
        self.assertIsNotNone(line, result.stderr)
        for row in json.loads(line.split("RESULT", 1)[1]):
            self.assertEqual(set(row["rest"]), {48})
            widths = [sum(sizes) for sizes in row["steps"]]
            self.assertLess(max(widths) - min(widths), 0.01)
            self.assertGreater(min(widths), sum(row["rest"]) + 20)
            self.assertLess(max(map(max, row["steps"])), 80.01)
            # The largest icon is the first at one end, the last at the other.
            self.assertEqual(row["steps"][0].index(max(row["steps"][0])), 0)
            self.assertEqual(row["steps"][-1].index(max(row["steps"][-1])), len(row["rest"]) - 1)


if __name__ == "__main__":
    unittest.main()
