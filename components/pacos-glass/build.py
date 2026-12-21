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

# Frosted glass: KWin's background contrast effect behind the panels,
# dialogs, Dock and launchpad, which deepens the colours seen through the
# blur, like the vibrancy of macOS. Contrast and intensity stay neutral so
# light and dark colour schemes keep their brightness. Breeze sets none.
# KWin dropped the effect by Plasma 6.8, where this does nothing.
plasmarc = destination / 'plasmarc'
settings = plasmarc.read_text(encoding='utf-8') if plasmarc.is_file() else ''
if '[ContrastEffect]' not in settings:
    settings = settings.rstrip('\n') + '\n\n[ContrastEffect]\nenabled=true\ncontrast=1.0\nintensity=1.0\nsaturation=1.7\n'
    plasmarc.write_text(settings.lstrip('\n'), encoding='utf-8')

# Preserve KDE's copyright notices and translations, but set the PacOS name.
metadata = json.loads((Path(__file__).parent / 'metadata.json').read_text(encoding='utf-8'))
(destination / 'metadata.json').write_text(json.dumps(metadata, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
