#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Build the PacOS Dark and PacOS Light colour schemes from the installed Breeze ones.

Usage: build.py SOURCE-DIR DESTINATION-DIR

Only the blues of the selection and the accent change, to those of macOS;
everything else stays as in the user's version of Breeze.
"""
import re
import sys
from pathlib import Path

SCHEMES = {
    # name: (Breeze scheme, display name, selection background)
    'PacOSDark': ('BreezeDark', 'PacOS Dark', '0,88,208'),
    'PacOSLight': ('BreezeLight', 'PacOS Light', '0,99,225'),
}
BREEZE_BLUE = '61,174,233'
ACCENT = '0,122,255'
# Accent-coloured text, readable on the dark and light backgrounds.
ACCENT_TEXT_ON_DARK = '64,156,255'
ACCENT_TEXT_ON_LIGHT = '0,99,225'
# The muted blue of Breeze's alternate button and selection backgrounds.
MUTED = {'30,87,116': '63,99,139', '163,212,250': '179,215,255'}
# Breeze's text colours for its bright selection are too dark for this one.
SELECTION_TEXT = {
    'ForegroundNormal': '255,255,255',
    'ForegroundActive': '255,255,255',
    'ForegroundInactive': '205,220,245',
    'ForegroundLink': '253,205,120',
    'ForegroundVisited': '225,205,255',
    'ForegroundNegative': '255,190,195',
    'ForegroundNeutral': '255,205,150',
    'ForegroundPositive': '160,240,185',
}


def is_dark(colour):
    red, green, blue = map(int, colour.split(',')[:3])
    return 0.299 * red + 0.587 * green + 0.114 * blue < 128


def recolour(text, scheme, name, selection):
    backgrounds = dict(re.findall(r'^\[(Colors:[^\n]+)\]\n(?:[^\[\n]*\n)*?BackgroundNormal=([\d,]+)$', text, re.M))
    group = ''
    lines = []
    for line in text.splitlines():
        if line.startswith('['):
            group = line[1:-1]
        key, equals, value = line.partition('=')
        if equals and group == 'General':
            if key.startswith('Name['):
                continue  # Breeze's translated names; "PacOS" is the same everywhere.
            value = {'Name': name, 'ColorScheme': scheme}.get(key, value)
        elif equals and group.startswith('Colors:'):
            if group.startswith('Colors:Selection') and key == 'BackgroundNormal':
                value = selection
            elif group.startswith('Colors:Selection') and key in SELECTION_TEXT:
                value = SELECTION_TEXT[key]
            elif key == 'BackgroundAlternate':
                value = MUTED.get(value, value)
            elif value == BREEZE_BLUE and key.startswith('Decoration'):
                value = ACCENT
            elif value == BREEZE_BLUE:
                value = ACCENT_TEXT_ON_DARK if is_dark(backgrounds[group]) else ACCENT_TEXT_ON_LIGHT
        lines.append(key + equals + value)
    return '\n'.join(lines) + '\n'


def main():
    source, destination = map(Path, sys.argv[1:3])
    destination.mkdir(parents=True, exist_ok=True)
    for scheme, (breeze, name, selection) in SCHEMES.items():
        original = source / f'{breeze}.colors'
        if not original.is_file():
            raise SystemExit(f'Breeze colour scheme is missing: {original}')
        text = recolour(original.read_text(encoding='utf-8'), scheme, name, selection)
        (destination / f'{scheme}.colors').write_text(text, encoding='utf-8')


if __name__ == '__main__':
    main()
