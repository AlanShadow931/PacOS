#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Make the icon themes PacOS Dark and PacOS Light from the PacOS icons and the
installed Breeze icons, which supply every icon PacOS does not draw.

    build.py /usr/share/icons OUTPUT

KDE looks for an icon in one theme at a time, and in each it also tries the
shorter names: without preferences-system-bluetooth, preferences-system does.
So the PacOS icons would stand in for Breeze's more special ones. The themes
therefore link to Breeze's icons whose names continue one of a PacOS icon.
"""
import os
import shutil
import sys
from pathlib import Path

KINDS = {"apps": "Applications", "places": "Places", "mimetypes": "MimeTypes"}
THEMES = (
    ("PacOS-Dark", "PacOS Dark", {"zh_TW": "PacOS 深色", "zh_CN": "PacOS 深色"}, ["breeze-dark", "breeze"]),
    ("PacOS-Light", "PacOS Light", {"zh_TW": "PacOS 淺色", "zh_CN": "PacOS 浅色"}, ["breeze"]),
)
SIZES = (("Desktop", 48, "16,22,32,48,64,128,256"), ("Toolbar", 22, "16,22,32,48"), ("MainToolbar", 22, "16,22,32,48"),
         ("Small", 16, "16,22,32,48"), ("Panel", 48, "16,22,32,48,64,128,256"), ("Dialog", 32, "16,22,32,48,64,128,256"))


def sections(path):
    """The folders an index.theme describes: {folder: [lines]}."""
    found, lines = {}, None
    for line in path.read_text(encoding="utf-8").splitlines():
        if line.startswith("["):
            lines = found.setdefault(line.strip("[] "), [])
        elif lines is not None and "=" in line and not line.startswith("#"):
            lines.append(line)
    found.pop("Icon Theme", None)
    return found


def stands_in(name, drawn):
    """Whether a PacOS icon would be found for this other name."""
    while "-" in name:
        name = name.rpartition("-")[0]
        if name in drawn:
            return True
    return False


def build(source, icons, out):
    drawn = {file.stem for kind in KINDS for file in (source / kind).glob("*.svg")}
    for folder, name, names, bases in THEMES:
        theme = out / folder
        shutil.rmtree(theme, ignore_errors=True)
        theme.mkdir(parents=True)
        described = {}
        for kind, context in KINDS.items():
            if folder == THEMES[0][0]:
                shutil.copytree(source / kind, theme / kind, symlinks=True)
            else:
                os.symlink(f"../{THEMES[0][0]}/{kind}", theme / kind)
            described[kind] = ["Size=48", f"Context={context}", "Type=Scalable", "MinSize=16", "MaxSize=512"]
        linked = set()
        for base in bases:
            index = icons / base / "index.theme"
            if not index.is_file():
                continue
            for path, lines in sections(index).items():
                for file in sorted((icons / base / path).glob("*.svg")):
                    if file.stem in drawn or (path, file.stem) in linked or not stands_in(file.stem, drawn):
                        continue
                    linked.add((path, file.stem))
                    place = theme / "breeze" / path
                    place.mkdir(parents=True, exist_ok=True)
                    os.symlink(file, place / file.name)
                    described[f"breeze/{path}"] = lines
        scaled = [path for path, lines in described.items() if any(x.startswith("Scale=") and x != "Scale=1" for x in lines)]
        # FollowsColorScheme makes KDE recolour the icons that come from Breeze.
        text = [f"[Icon Theme]\nName={name}", *(f"Name[{lang}]={value}" for lang, value in names.items()),
                "Comment=Flat PacOS icons, with Breeze for the others", f"Inherits={bases[0]},hicolor",
                "FollowsColorScheme=true", "Example=folder"]
        for use, size, sizes in SIZES:
            text += [f"{use}Default={size}", f"{use}Sizes={sizes}"]
        text.append("Directories=" + ",".join(path for path in described if path not in scaled))
        if scaled:
            text.append("ScaledDirectories=" + ",".join(scaled))
        for path, lines in described.items():
            text += ["", f"[{path}]", *lines]
        (theme / "index.theme").write_text("\n".join(text) + "\n", encoding="utf-8")


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit("Usage: build.py ICONS-FOLDER OUTPUT")
    build(Path(__file__).resolve().parent, Path(sys.argv[1]), Path(sys.argv[2]))
