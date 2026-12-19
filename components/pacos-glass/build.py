#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Build PacOS Glass using the user's installed Breeze style assets."""
import gzip
import json
import shutil
import sys
from pathlib import Path

source, destination = map(Path, sys.argv[1:3])
if not (source / 'metadata.json').is_file():
    raise SystemExit(f'Breeze Plasma style is missing: {source}')

shutil.copytree(source, destination, dirs_exist_ok=True)
for relative, opacity in {
    'dialogs/background.svgz': '0.72',
    'widgets/panel-background.svgz': '0.60',
    'translucent/dialogs/background.svgz': '0.72',
    'translucent/widgets/panel-background.svgz': '0.60',
}.items():
    path = destination / relative
    with gzip.open(path, 'rt', encoding='utf-8') as handle:
        original = handle.read()
    revised = original.replace('opacity:0.85;fill:currentColor', f'opacity:{opacity};fill:currentColor')
    if original == revised:
        print(f'Breeze asset changed upstream; retaining its current appearance: {relative}', file=sys.stderr)
        continue
    with gzip.open(path, 'wt', encoding='utf-8') as handle:
        handle.write(revised)

# KWin draws its screen-edge glow from widgets/glowbar. PacOS reveals the Dock
# like macOS, without a glow (which also could not follow the Dock's width
# while it retracts), so keep every element but make them all transparent.
glow_ids = ('topleft', 'top', 'topright', 'left', 'center', 'right',
            'bottomleft', 'bottom', 'bottomright', 'line', 'rad')
glow = ['<?xml version="1.0" encoding="UTF-8"?>',
        '<!-- SPDX-License-Identifier: GPL-3.0-or-later -->',
        '<svg xmlns="http://www.w3.org/2000/svg" width="96" height="96" viewBox="0 0 96 96">']
for index, element in enumerate(glow_ids):
    x, y = 8 * (index % 4) * 3, 8 * (index // 4) * 3
    glow.append(f'  <rect id="{element}" x="{x}" y="{y}" width="8" height="8" fill="#000000" fill-opacity="0"/>')
glow.append('</svg>')
with gzip.open(destination / 'widgets/glowbar.svgz', 'wt', encoding='utf-8') as handle:
    handle.write('\n'.join(glow) + '\n')

# Preserve KDE's copyright notices and translations, but set the PacOS name.
metadata = json.loads((Path(__file__).parent / 'metadata.json').read_text(encoding='utf-8'))
(destination / 'metadata.json').write_text(json.dumps(metadata, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
