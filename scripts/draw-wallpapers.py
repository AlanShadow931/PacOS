#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Draw the PacOS wallpapers from scratch: dunes, aurora and ribbons, each in
a neon (violet and amber) and an ocean colourway, light and dark.

Writes one Plasma wallpaper package per design and colourway to
components/wallpapers/: the light image in contents/images and the dark one
in contents/images_dark, which Plasma picks by the colour scheme.
Needs numpy and Pillow; the installer only copies the result.

    scripts/draw-wallpapers.py [--size 3840x2160] [--only dunes]
"""
import argparse
import json
import os
import sys
import numpy as np
from PIL import Image


def c(hexstr):
    return np.array([int(hexstr[i:i + 2], 16) / 255 for i in (1, 3, 5)], dtype=np.float32)


def mix(a, b, t):
    t = np.clip(t, 0, 1)[..., None]
    return a * (1 - t) + b * t


def smooth(e0, e1, v):
    t = np.clip((v - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


class Canvas:
    def __init__(self, w, h):
        self.w, self.h = w, h
        self.x = np.linspace(0, 1, w, dtype=np.float32)[None, :]
        self.y = np.linspace(0, 1, h, dtype=np.float32)[:, None]
        self.aspect = w / h

    def fill(self, col):
        return np.ones((self.h, self.w, 3), dtype=np.float32) * c(col)

    def gradient(self, a, b, t):
        return mix(self.fill(a), self.fill(b), t)

    def blob(self, cx, cy, r):
        return np.exp(-(((self.x - cx) * self.aspect) ** 2 + (self.y - cy) ** 2) / (r * r))


def finish(cv, img, seed, vignette=0.35):
    vig = 1 - vignette * ((cv.x - 0.5) ** 2 * 1.2 + (cv.y - 0.45) ** 2)
    img = img * vig[..., None]
    img = img + np.random.default_rng(seed).normal(0, 1.2 / 255, img.shape).astype(np.float32)
    return np.clip(img, 0, 1)


# ---- designs ------------------------------------------------------------
PALETTES = {
    "dunes": {
        "dark": dict(sky=("#120c2e", "#2a0f3d"), glow="#3b2a8c",
                     bands=[("#5b3fd1", "#2b1a6b"), ("#8a46d8", "#3a1660"), ("#d1508f", "#5a1648"),
                            ("#f08a5d", "#7a2440"), ("#ffb46b", "#a0384a")]),
        "light": dict(sky=("#e9e4ff", "#ffe9e4"), glow="#ffffff",
                      bands=[("#b9a8ff", "#8d7bf0"), ("#d2a6f5", "#a679de"), ("#f5a9c8", "#e07aa6"),
                             ("#ffc3a1", "#f2967a"), ("#ffe0b3", "#ffb88a")]),
    },
    "aurora": {
        "dark": dict(sky=("#070a1f", "#1a0f33"), horizon="#3a1f5c",
                     curtains=[("#ff7ab8", "#6b4dff", .58, .30), ("#a77bff", "#3a5bff", .50, .26),
                               ("#ffab73", "#d9509b", .66, .20)]),
        "light": dict(sky=("#e9e7ff", "#fff1ef"), horizon="#ffe2ec",
                      curtains=[("#ff9cc8", "#b3a3ff", .58, .30), ("#c3a6ff", "#9fb3ff", .50, .26),
                                ("#ffc39e", "#f0a3cc", .66, .20)]),
    },
    "ribbons": {
        "dark": dict(base=("#0e0a24", "#1d0c30"),
                     ribbons=["#4d6bff", "#8f5bff", "#e15aa8", "#ff9466"]),
        "light": dict(base=("#f2efff", "#fff0ec"),
                      ribbons=["#8fa3ff", "#b99cff", "#f4a3cb", "#ffbf9a"]),
    },
    # The other colourway: sea and forest, from deep navy to mint and sand.
    "dunes-ocean": {
        "dark": dict(sky=("#06142a", "#0a2233"), glow="#1d4f7a",
                     bands=[("#2463c9", "#0e2a5c"), ("#1b8fb8", "#0b3a52"), ("#16b39a", "#0a4a45"),
                            ("#5fd39a", "#145a45"), ("#d8e6a0", "#4f7a55")]),
        "light": dict(sky=("#e3f1ff", "#e8fbf3"), glow="#ffffff",
                      bands=[("#9cc2ff", "#6f9ff0"), ("#8fd3ea", "#5fb4d6"), ("#8fe3cf", "#5cc6ad"),
                             ("#b8efc6", "#86d8a0"), ("#f0f5c8", "#d5e3a0")]),
    },
    "aurora-ocean": {
        "dark": dict(sky=("#03091a", "#071d29"), horizon="#0f3b4a",
                     curtains=[("#5cffb0", "#1f7fff", .58, .30), ("#2ee6c8", "#3b3fd6", .50, .26),
                               ("#c6f56f", "#16b3c9", .66, .20)]),
        "light": dict(sky=("#e6f1ff", "#ecfbf4"), horizon="#dff7ee",
                      curtains=[("#8ff0c4", "#a3c2ff", .58, .30), ("#93ecdc", "#b3b5ff", .50, .26),
                                ("#dbf5a6", "#93d9e8", .66, .20)]),
    },
    "ribbons-ocean": {
        "dark": dict(base=("#05101f", "#08202a"),
                     ribbons=["#2f6bff", "#14a8c9", "#22c99a", "#a6dd6a"]),
        "light": dict(base=("#eef5ff", "#eefcf5"),
                      ribbons=["#97b8ff", "#8cd6e8", "#93e6c6", "#d3ee9f"]),
    },
}


def dunes(cv, p, dark):
    img = cv.gradient(*p["sky"], cv.x * 0.6 + cv.y * 0.4)
    img = mix(img, cv.fill(p["glow"]), cv.blob(0.78, 0.18, 0.35) * (0.55 if dark else 0.7))
    specs = [(0.52, 0.10, 0.3), (0.60, 0.09, 1.7), (0.68, 0.08, 3.1), (0.76, 0.07, 4.4), (0.86, 0.05, 5.6)]
    alphas = [0.70, 0.78, 0.82, 0.86, 0.90] if dark else [0.75, 0.82, 0.86, 0.90, 0.94]
    for (base, amp, phase), (top, bottom), alpha in zip(specs, p["bands"], alphas):
        edge = (base + amp * np.sin(2 * np.pi * 0.85 * cv.x + phase)
                + amp * 0.45 * np.sin(2 * np.pi * 1.9 * cv.x + phase * 1.7) - 0.10 * (cv.x - 0.5))
        depth = cv.y - edge
        # Crisp edges: a 1-2 px step, a thin rim light and a short shadow;
        # wide ones read as out of focus, and a grey shadow as haze on light.
        body = smooth(-0.0006, 0.0006, depth)
        shade = cv.gradient(top, bottom, depth / 0.35)
        rim = np.exp(-np.maximum(depth, 0) / 0.004) * body
        shade = shade + rim[..., None] * (0.16 if dark else 0.14)
        shadow = np.exp(-np.maximum(-depth, 0) / 0.010) * (1 - body) * (0.22 if dark else 0.05)
        img = img * (1 - shadow[..., None])
        a = (body * alpha)[..., None]
        img = img * (1 - a) + shade * a
    return img


def aurora(cv, p, dark):
    """Curtains of light: a bright lower edge that wanders across the sky,
    fading upward in vertical rays."""
    img = cv.gradient(*p["sky"], cv.y)
    img = mix(img, cv.fill(p["horizon"]), smooth(0.55, 1.0, cv.y) * 0.8)
    if dark:
        rng = np.random.default_rng(11)
        stars = rng.random((cv.h, cv.w)) > 0.9993
        img = img + (stars * rng.random((cv.h, cv.w)) * 0.6 * (1 - cv.y))[..., None]
    for i, (edge_col, top_col, base, height) in enumerate(p["curtains"]):
        x = cv.x
        edge = (base + 0.10 * np.sin(2 * np.pi * (0.9 * x + 0.17 * i) + i)
                + 0.04 * np.sin(2 * np.pi * (2.3 * x) + 2 * i) - 0.12 * (x - 0.5) * (1 if i % 2 else -1))
        above = edge - cv.y                       # > 0 above the lower edge
        fade = np.where(above > 0, np.exp(-above / height), np.exp(above / 0.012))
        # Rays: fine vertical striations that sway a little with height.
        sway = x + 0.004 * np.sin(2 * np.pi * 1.5 * cv.y + i)
        rays = 0.78
        for k, (f, amp) in enumerate([(23.0, 0.09), (41.7, 0.07), (67.3, 0.05), (113.9, 0.04)]):
            # Each set of rays waxes and wanes along the curtain, so they
            # never line up into a regular pattern.
            env = 0.5 + 0.5 * np.sin(2 * np.pi * (1.1 + 0.7 * k) * x + 3.1 * k + i)
            rays = rays + amp * env * np.sin(2 * np.pi * f * sway + 1.7 * k + i)
        rays = 1 - (1 - rays) * smooth(0.0, 0.08, above)   # solid along the edge itself
        # The curtain is brighter in some places than others along its length.
        along = 0.45 + 0.55 * smooth(-0.2, 0.9, np.sin(2 * np.pi * (0.6 * x + 0.23 * i) + 1.3 * i))
        strength = np.clip(fade * rays * along, 0, 1)
        colour = mix(cv.fill(edge_col), cv.fill(top_col), np.clip(above / (height * 1.6), 0, 1))
        if dark:
            img = img + colour * (strength * 0.75)[..., None]
        else:
            img = mix(img, colour, np.clip(strength * 1.15, 0, 1))
    return np.clip(img, 0, 1)


def ribbons(cv, p, dark):
    img = cv.gradient(*p["base"], cv.x * 0.4 + cv.y * 0.6)
    for i, col in enumerate(p["ribbons"]):
        center = 0.30 + 0.17 * i + 0.16 * np.sin(2 * np.pi * (0.7 * cv.x) + i * 0.9) - 0.35 * (cv.x - 0.5)
        width = 0.055 + 0.03 * np.sin(2 * np.pi * 1.3 * cv.x + i)
        d = (cv.y - center) / width
        # A 1-2 px edge, as on the dunes; a soft one reads as out of focus.
        edge = 0.0006 / width
        body = smooth(1.0 + edge, 1.0 - edge, np.abs(d))
        light = 0.5 + 0.5 * np.cos(np.clip(d, -1, 1) * np.pi / 2) ** 2
        shade = cv.fill(col) * (0.55 + 0.6 * light[..., None]) if dark else \
            mix(cv.fill(col), cv.fill("#ffffff"), (1 - light) * 0.35)
        glow = np.exp(-np.maximum(np.abs(d) - 1, 0) / 0.3) * (1 - body)
        img = mix(img, cv.fill(col), glow * (0.18 if dark else 0.12))
        img = mix(img, np.clip(shade, 0, 1), body * 0.92)
    return img


DESIGNS = {"dunes": dunes, "aurora": aurora, "ribbons": ribbons}


NAMES = {
    "dunes": ("Dunes", "沙丘", "沙丘"),
    "aurora": ("Aurora", "極光", "极光"),
    "ribbons": ("Ribbons", "緞帶", "缎带"),
}


def draw(design, mode, w, h):
    cv = Canvas(w, h)
    img = DESIGNS[design.split("-")[0]](cv, PALETTES[design][mode], mode == "dark")
    img = finish(cv, img, seed=len(design) * 7 + (mode == "dark"), vignette=0.35 if mode == "dark" else 0.12)
    return Image.fromarray((img * 255 + 0.5).astype(np.uint8))


def write_package(root, design, w, h):
    shape, *colourway = design.split("-")
    en, tw, cn = NAMES[shape]
    folder = "PacOS-" + "-".join(part.capitalize() for part in design.split("-"))
    # Two colourways, named in pairs; the neon one keeps the plain folder
    # names that the global theme and existing desktops refer to.
    if colourway:
        en, tw, cn = en + " (Ocean)", tw + "（海洋）", cn + "（海洋）"
    else:
        en, tw, cn = en + " (Neon)", tw + "（霓虹）", cn + "（霓虹）"
    package = os.path.join(root, folder)
    for mode, sub in (("light", "images"), ("dark", "images_dark")):
        os.makedirs(os.path.join(package, "contents", sub), exist_ok=True)
        draw(design, mode, w, h).save(os.path.join(package, "contents", sub, f"{w}x{h}.jpg"),
                                      quality=90, subsampling=0, optimize=True)
    metadata = {"KPlugin": {
        "Authors": [{"Name": "PacOS"}],
        "Id": folder,
        "License": "GPL-3.0-or-later",
        "Name": "PacOS " + en,
        "Name[zh_TW]": "PacOS " + tw,
        "Name[zh_CN]": "PacOS " + cn,
    }}
    with open(os.path.join(package, "metadata.json"), "w", encoding="utf-8") as f:
        json.dump(metadata, f, ensure_ascii=False, indent=4)
        f.write("\n")
    print(package)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--size", default="3840x2160")
    parser.add_argument("--only", help="draw only the designs whose name starts with this")
    parser.add_argument("--out", default=os.path.join(os.path.dirname(os.path.abspath(__file__)),
                                                      "..", "components", "wallpapers"))
    args = parser.parse_args()
    w, h = (int(v) for v in args.size.split("x"))
    for design in PALETTES:
        if not args.only or design.startswith(args.only):
            write_package(os.path.normpath(args.out), design, w, h)
