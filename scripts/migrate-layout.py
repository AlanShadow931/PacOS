#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Migrate a stopped legacy PacOS shell without changing applet identities or settings."""
import os
import re
import shutil
import sys
import tempfile
from pathlib import Path

LEGACY_SHELL = "local.asomya.desktop"
PACOS_SHELL = "local.pacos.shell"
APPLET_RENAMES = {
    b"local.asomya.dock": b"local.pacos.dock",
    b"local.asomya.systemmenu": b"local.pacos.systemmenu",
}


def write_atomic(path, data, mode):
    with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as handle:
        temporary = Path(handle.name)
        handle.write(data)
    try:
        temporary.chmod(mode & 0o777)
        os.replace(temporary, path)
    finally:
        temporary.unlink(missing_ok=True)


def replace_value(data, key, old, new):
    pattern = rb"(?m)^" + re.escape(key + b"=" + old) + rb"(?=\r?$)"
    return re.sub(pattern, key + b"=" + new, data)


def migrate_layout(config, backup):
    legacy = config / f"plasma-{LEGACY_SHELL}-appletsrc"
    target = config / f"plasma-{PACOS_SHELL}-appletsrc"
    shell_config = config / "plasmashellrc"
    if not legacy.is_file() or not shell_config.is_file():
        raise FileNotFoundError("Legacy PacOS layout or shell configuration is missing")

    # The running legacy shell is authoritative. Its original file remains intact;
    # an existing target (for example, a previously attempted migration) is backed up.
    backup.mkdir(parents=True, exist_ok=True)
    for path in (legacy, target, shell_config):
        if path.is_file():
            shutil.copy2(path, backup / path.name)

    layout = legacy.read_bytes()
    for old, new in APPLET_RENAMES.items():
        layout = replace_value(layout, b"plugin", old, new)
    shell = replace_value(shell_config.read_bytes(), b"shell", LEGACY_SHELL.encode(), PACOS_SHELL.encode())

    write_atomic(target, layout, legacy.stat().st_mode)
    write_atomic(shell_config, shell, shell_config.stat().st_mode)


if __name__ == "__main__":
    migrate_layout(Path(sys.argv[1]), Path(sys.argv[2]))
