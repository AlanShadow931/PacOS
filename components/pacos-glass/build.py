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

# The highlight of lists, grids and menus in widgets: a rounded fill without
# Breeze's outline. Plasma keeps the ordinary text colour on "hover", so that is
# a tint, readable on light and dark; "selected", an item being pressed, comes
# with the text colour for highlights.
CORNER, MIDDLE = 5, 30  # Breeze's margins; the system menu's corners


def highlight(prefix, opacity, x):
    x1, x2, x3 = x + CORNER, x + CORNER + MIDDLE, x + 2 * CORNER + MIDDLE
    y, y1, y2, y3 = 10, 10 + CORNER, 10 + CORNER + MIDDLE, 10 + 2 * CORNER + MIDDLE
    arc = f'A{CORNER},{CORNER} 0 0 1'
    shapes = {
        'center': f'M{x1},{y1}H{x2}V{y2}H{x1}Z',
        'left': f'M{x},{y1}H{x1}V{y2}H{x}Z',
        'right': f'M{x2},{y1}H{x3}V{y2}H{x2}Z',
        'top': f'M{x1},{y}H{x2}V{y1}H{x1}Z',
        'bottom': f'M{x1},{y2}H{x2}V{y3}H{x1}Z',
        'topleft': f'M{x1},{y}V{y1}H{x}{arc} {x1},{y}Z',
        'topright': f'M{x2},{y}{arc} {x3},{y1}H{x2}Z',
        'bottomright': f'M{x2},{y2}H{x3}{arc} {x2},{y3}Z',
        'bottomleft': f'M{x},{y2}H{x1}V{y3}{arc} {x},{y2}Z',
    }
    return ''.join(
        f'<path id="{prefix}-{name}" class="ColorScheme-Highlight" d="{d}" '
        f'style="fill:currentColor;fill-opacity:{opacity}"/>\n'
        for name, d in shapes.items()
    )


with gzip.open(destination / 'widgets/viewitem.svgz', 'wt', encoding='utf-8') as handle:
    handle.write(
        '<svg xmlns="http://www.w3.org/2000/svg" width="260" height="60" viewBox="0 0 260 60">\n'
        '<style id="current-color-scheme" type="text/css">.ColorScheme-Highlight{color:#3daee9;}</style>\n'
        '<rect id="hint-tile-center" width="5" height="5"/>\n'
        + highlight('normal', 0, 10)
        + highlight('hover', 0.28, 70)
        + highlight('selected', 0.8, 130)
        + highlight('selected+hover', 1, 190)
        + '</svg>\n'
    )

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
