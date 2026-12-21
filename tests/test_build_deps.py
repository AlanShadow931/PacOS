# SPDX-License-Identifier: GPL-3.0-or-later
import os
import re
import subprocess
import tempfile
import unittest
from pathlib import Path

root = Path(__file__).resolve().parents[1]
readme = (root / "README.md").read_text()
section = readme.split("## Build dependencies", 1)[1].split("\n## ", 1)[0]

# os-release IDs, the README heading of their list, and the extra package for
# --inner-corners (None: the KDE packages ship their headers).
distributions = [
    ('ID=neon\nID_LIKE="ubuntu debian"', "KDE neon and Debian 13", "kwin-dev"),
    ("ID=debian", "KDE neon and Debian 13", "kwin-dev"),
    ("ID=fedora", "Fedora KDE", "kwin-devel"),
    ('ID="opensuse-tumbleweed"\nID_LIKE="opensuse suse"', "openSUSE Tumbleweed", "kwin6-devel"),
    ("ID=arch", "Arch Linux", None),
    ("ID=endeavouros\nID_LIKE=arch", "Arch Linux", None),
]


def readme_command(heading):
    part = section.split(heading, 1)[1]
    return re.search(r"```bash\n(.+?)\n```", part, re.S).group(1)


def build_deps(os_release, *args):
    with tempfile.NamedTemporaryFile("w") as file:
        file.write(os_release + "\n")
        file.flush()
        return subprocess.run(
            [root / "scripts/build-deps.sh", *args],
            env={**os.environ, "PACOS_OS_RELEASE": file.name},
            capture_output=True, text=True,
        )


class BuildDepsTest(unittest.TestCase):
    def test_commands_match_readme(self):
        for os_release, heading, kwin in distributions:
            with self.subTest(os_release):
                result = build_deps(os_release)
                self.assertEqual(result.returncode, 0)
                self.assertEqual(result.stdout.strip(), readme_command(heading))

    def test_inner_corners_adds_kwin_headers(self):
        for os_release, heading, kwin in distributions:
            with self.subTest(os_release):
                result = build_deps(os_release, "--inner-corners")
                expected = readme_command(heading) + (f" {kwin}" if kwin else "")
                self.assertEqual(result.stdout.strip(), expected)
                if kwin:
                    part = section.split(heading, 1)[1]
                    self.assertIn(f"Add `{kwin}` for `--inner-corners`", part)

    def test_unknown_distribution_prints_nothing(self):
        result = build_deps("ID=gentoo")
        self.assertEqual(result.returncode, 1)
        self.assertEqual(result.stdout, "")


if __name__ == "__main__":
    unittest.main()
