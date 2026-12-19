# SPDX-License-Identifier: GPL-3.0-or-later
import importlib.util
import tempfile
import unittest
from pathlib import Path

spec = importlib.util.spec_from_file_location(
    "migrate_layout", Path(__file__).resolve().parents[1] / "scripts/migrate-layout.py"
)
migration = importlib.util.module_from_spec(spec)
spec.loader.exec_module(migration)


class LayoutMigrationTest(unittest.TestCase):
    def test_preserves_panel_ids_order_and_pins_and_backs_up_existing_target(self):
        with tempfile.TemporaryDirectory() as directory:
            config = Path(directory)
            backup = config / "backup"
            old = config / "plasma-local.asomya.desktop-appletsrc"
            new = config / "plasma-local.pacos.shell-appletsrc"
            shell = config / "plasmashellrc"
            original = b"""[Containments][2][Applets][31]
plugin=local.asomya.systemmenu
[Containments][2][General]
AppletOrder=31;29;30
[Containments][28][Applets][5]
plugin=local.asomya.dock
[Containments][28][Applets][5][Configuration][General]
launchers=applications:one.desktop,applications:two.desktop
launcherCategories=true
iconSize=48
magnificationSize=80
note=local.asomya.dock
[Containments][28][General]
AppletOrder=5
"""
            shell_data = b"""[PlasmaViews][Panel 2]
shell=local.asomya.desktop
panelOpacity=2
[PlasmaViews][Panel 28]
shell=local.asomya.desktop
panelVisibility=1
[PlasmaViews][Panel 99]
shell=org.kde.plasma.desktop
[Shell]
ShellPackage=local.asomya.desktop
"""
            old.write_bytes(original)
            old.chmod(0o600)
            new.write_bytes(b"previous attempted migration")
            shell.write_bytes(shell_data)

            migration.migrate_layout(config, backup)

            expected = original.replace(b"plugin=local.asomya.dock", b"plugin=local.pacos.dock").replace(
                b"plugin=local.asomya.systemmenu", b"plugin=local.pacos.systemmenu"
            )
            self.assertEqual(new.read_bytes(), expected)
            self.assertEqual(new.stat().st_mode & 0o777, 0o600)
            self.assertEqual(old.read_bytes(), original)
            self.assertEqual(shell.read_bytes(), shell_data.replace(b"shell=local.asomya.desktop", b"shell=local.pacos.shell"))
            self.assertEqual((backup / new.name).read_bytes(), b"previous attempted migration")
            self.assertEqual((backup / old.name).read_bytes(), original)
            self.assertEqual((backup / shell.name).read_bytes(), shell_data)

    def test_missing_legacy_layout_fails_before_writing(self):
        with tempfile.TemporaryDirectory() as directory:
            config = Path(directory)
            shell = config / "plasmashellrc"
            shell.write_text("[Shell]\nShellPackage=local.asomya.desktop\n")
            with self.assertRaises(FileNotFoundError):
                migration.migrate_layout(config, config / "backup")
            self.assertFalse((config / "plasma-local.pacos.shell-appletsrc").exists())


if __name__ == "__main__":
    unittest.main()
