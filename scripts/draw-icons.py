#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Draw the PacOS icons from scratch, flat: solid colours only, with no
gradients, highlights, outlines or shadows.

Writes them to components/pacos-icons/, with a link for every other name an
icon goes by. The installer makes the icon themes PacOS Dark and PacOS Light
from them (components/pacos-icons/build.py).

    scripts/draw-icons.py [folder]
"""
import math
import os
import shutil
import sys
from pathlib import Path

WHITE, NAVY, SLATE, PAPER, GREY = "#ffffff", "#2c3145", "#66708c", "#f4f5fa", "#c3c8d8"
RAINBOW = RED, ORANGE, YELLOW, GREEN, TEAL, BLUE, VIOLET, PURPLE, PINK = (
    "#ff6159", "#ffa53d", "#ffd23f", "#34c759", "#2ec4c6", "#3d8bfd", "#6e6af0", "#b15cf2", "#f25ca2")


# ---- shapes, on a 96 x 96 grid ----------------------------------------------
def num(v):
    return f"{v:.2f}".rstrip("0").rstrip(".")


def pts(*v):
    return " ".join(num(x) for x in v)


def rounded(x, y, w, h, r):
    k = r * 0.4477
    X, Y = x + w, y + h
    return (f"M{pts(x + r, y)}H{num(X - r)}C{pts(X - k, y, X, y + k, X, y + r)}V{num(Y - r)}"
            f"C{pts(X, Y - k, X - k, Y, X - r, Y)}H{num(x + r)}C{pts(x + k, Y, x, Y - k, x, Y - r)}"
            f"V{num(y + r)}C{pts(x, y + k, x + k, y, x + r, y)}Z")


def disc(x, y, r):
    return rounded(x - r, y - r, 2 * r, 2 * r, r)


def arc(x, y, r, a, b):
    """Clockwise from a to b, in degrees from the top."""
    n = max(1, math.ceil((b - a) / 60))
    t = [math.radians(a + (b - a) * i / n) for i in range(n + 1)]
    h = 4 / 3 * math.tan((t[1] - t[0]) / 4) * r
    at = lambda u: (x + r * math.sin(u), y - r * math.cos(u))
    out = "M" + pts(*at(t[0]))
    for u, v in zip(t, t[1:]):
        (ux, uy), (vx, vy) = at(u), at(v)
        out += "C" + pts(ux + h * math.cos(u), uy + h * math.sin(u), vx - h * math.cos(v), vy - h * math.sin(v), vx, vy)
    return out


def star(x, y, r, points=4, inner=0.36):
    p = []
    for i in range(points * 2):
        a, q = math.pi * i / points, r if i % 2 == 0 else r * inner
        p.append(pts(x + q * math.sin(a), y - q * math.cos(a)))
    return "M" + "L".join(p) + "Z"


def spark(x, y, r):
    k = r * 0.16
    m = 2.2 * k
    return (f"M{pts(x, y - r)}C{pts(x + k, y - m, x + m, y - k, x + r, y)}C{pts(x + m, y + k, x + k, y + m, x, y + r)}"
            f"C{pts(x - k, y + m, x - m, y + k, x - r, y)}C{pts(x - m, y - k, x - k, y - m, x, y - r)}Z")


# The plate every app icon shares; pacos-dock/src/iconplates.cpp draws the same
# one behind the icons of other apps. Its corners ease into the sides: they
# start 27 from the corner, with the control points 7.2 from it.
PLATE = ("M29 2H67C86.8 2 94 9.2 94 29V67C94 86.8 86.8 94 67 94H29C9.2 94 2 86.8 2 67V29C2 9.2 9.2 2 29 2Z")


class Icon:
    def __init__(self):
        self.parts = []

    def fill(self, d, colour, transform=""):
        self.parts.append(f'<path d="{d}" fill="{colour}"' + (f' transform="{transform}"' if transform else "") + "/>")

    def line(self, d, colour, width, transform="", cap="round"):
        self.parts.append(f'<path d="{d}" fill="none" stroke="{colour}" stroke-width="{num(width)}" stroke-linecap="{cap}"'
                          ' stroke-linejoin="round"' + (f' transform="{transform}"' if transform else "") + "/>")

    def svg(self):
        return ('<svg xmlns="http://www.w3.org/2000/svg" width="96" height="96" viewBox="0 0 96 96">\n'
                "  <!-- SPDX-License-Identifier: GPL-3.0-or-later; drawn by PacOS's scripts/draw-icons.py -->\n"
                + "".join(f"  {part}\n" for part in self.parts) + "</svg>\n")


ICONS = {"apps": {}, "places": {}, "mimetypes": {}}


def app(plate, *names):
    """An app icon, under every name it goes by."""
    def wrap(draw):
        icon = Icon()
        icon.fill(PLATE, plate)
        draw(icon)
        ICONS["apps"][names[0]] = (icon.svg(), names[1:])
        return draw
    return wrap


# ---- apps ---------------------------------------------------------------------
@app(NAVY, "pacos-launchpad")
def launchpad(i):
    for n, colour in enumerate(RAINBOW):
        i.fill(rounded(16 + 23 * (n % 3), 16 + 23 * (n // 3), 18, 18, 5.5), colour)


@app(SLATE, "preferences-system", "systemsettings", "org.kde.systemsettings")
def settings(i):
    for y, knob, colour in (29, 62, YELLOW), (48, 34, TEAL), (67, 57, PINK):
        i.line(f"M22 {y}H74", "#a3aabd", 6)
        i.line(f"M22 {y}H{knob}", WHITE, 6)
        i.fill(disc(knob, y, 8.5), colour)


@app(BLUE, "org.kde.dolphin", "system-file-manager", "dolphin")
def files(i):
    i.fill("M79 56C75 54 73.5 51 72.5 47.5C69.5 36 60 28.5 49 27.5C46.5 22.5 42 19 35.5 18"
           "C38 21.5 38.7 25 38 28.5C27 31.5 19.5 40.5 18.5 53C15 54.5 11.5 58 10 63"
           "C14.5 61.3 18 61.3 21.5 62.8C23.3 66.5 26.5 69 31 70C30.5 65 28.7 61 25.7 57.7"
           "C28.5 50 35 45.5 43 45.5C45.5 45.5 47.8 45.9 50 46.5C48.8 51 49.5 55.5 52.5 60"
           "C54.5 55.5 57.5 52 61.5 50C65 53.5 69 57.5 73 58.5C75.5 59 78 58.2 79 56Z",
           WHITE, "translate(3 4)")


@app(VIOLET, "plasmadiscover", "org.kde.discover", "muondiscover")
def discover(i):
    i.line("M35.5 43V32C35.5 25 41 19.5 48 19.5C55 19.5 60.5 25 60.5 32V43", "#c9c7fb", 6)
    i.fill("M29 36H67C69.5 36 71.5 37.8 71.8 40.3L75 69.5C75.5 74 72.2 77.5 68 77.5H28C23.8 77.5 20.5 74 21 69.5"
           "L24.2 40.3C24.5 37.8 26.5 36 29 36Z", WHITE)
    i.fill(spark(48, 57, 14), VIOLET)


@app(NAVY, "utilities-system-monitor", "org.kde.plasma-systemmonitor", "org.kde.ksysguard", "ksysguardd")
def monitor(i):
    i.line("M14 52H29L36 35L46 69L57 26L64.5 52H82", GREEN, 6.5)


@app(PAPER, "kwrite", "org.kde.kwrite", "accessories-text-editor")
def kwrite(i):
    for y, x in (28, 62), (42, 48), (56, 40), (70, 34):
        i.line(f"M20 {y}H{x}", GREY, 6)
    turn = "rotate(45 60 52)"
    i.fill(rounded(54.5, 22, 11, 9, 3), PINK, turn)
    i.fill("M54.5 33H65.5V68H54.5Z", ORANGE, turn)
    i.fill("M54.5 70H65.5L61.6 80.5C61 82 59 82 58.4 80.5Z", NAVY, turn)


@app("#3b4cc0", "kate", "org.kde.kate")
def kate(i):
    i.line("M35 31L18.5 48L35 65", WHITE, 7)
    i.line("M61 31L77.5 48L61 65", WHITE, 7)
    i.line("M53.5 26L42.5 70", "#8fa0ff", 7)


@app(ORANGE, "gwenview", "org.kde.gwenview")
def gwenview(i):
    i.fill(disc(66, 29, 10), "#fff3c4")
    # The hills end on the plate's edge: its left side and lower left corner,
    # and the rest of its lower right corner from (92.9, 78.3) on.
    i.fill("M2 64.09L22.5 44.5C25.5 41.7 29.5 41.7 32.5 44.5L60 70.8V94H29C9.2 94 2 86.8 2 67Z", "#f25c7a")
    i.fill("M29.6 94L62 53.5C64.7 50.2 69.3 50.2 72 53.5L92.9 78.3C90.22 89.62 82.44 94 67 94Z", "#8a3fc7")


@app(PURPLE, "spectacle", "org.kde.spectacle")
def spectacle(i):
    for flip in "", "translate(96 0) scale(-1 1)", "translate(0 96) scale(1 -1)", "translate(96 96) scale(-1 -1)":
        i.line("M21 36V29C21 24.5 24.5 21 29 21H36", WHITE, 6.5, flip)
    i.fill(disc(48, 48, 15), WHITE)
    i.fill(disc(48, 48, 8.5), "#5b2a9e")
    i.fill(disc(51.5, 44.5, 2.8), WHITE)


@app("#b9794a", "ark", "org.kde.ark")
def ark(i):
    i.fill("M20 40H76V71C76 75 73 78 69 78H27C23 78 20 75 20 71Z", "#ffe6c4")
    i.fill(rounded(15, 22, 66, 20, 6), "#ffcf96")
    i.fill("M42 22H54V54C54 57 51.5 59.5 48 59.5C44.5 59.5 42 57 42 54Z", "#8a5229")
    for y in 28, 36, 44:
        i.line(f"M45.5 {y}H50.5", "#ffe6c4", 3)
    i.fill(disc(48, 53, 2.8), "#ffe6c4")


@app(GREEN, "partitionmanager", "org.kde.partitionmanager")
def partitions(i):
    i.fill(rounded(20, 14, 56, 68, 10), WHITE)
    for a, b, colour in (6, 158, BLUE), (176, 268, YELLOW), (286, 348, RED):
        i.line(arc(48, 41, 15, a, b), colour, 9.5, cap="butt")
    i.line("M31 71H49", GREY, 5)
    i.fill(disc(63.5, 71, 3.3), GREEN)


@app("#1fa6b0", "hwinfo", "org.kde.kinfocenter", "kinfocenter")
def infocenter(i):
    for v in 37, 48, 59:
        i.line(f"M{v} 17V79", "#a8e6e8", 5)
        i.line(f"M17 {v}H79", "#a8e6e8", 5)
    i.fill(rounded(25, 25, 46, 46, 10), WHITE)
    i.fill(disc(48, 37.5, 3.9), "#1fa6b0")
    i.line("M48 47V59", "#1fa6b0", 6.5)


@app(PAPER, "filelight", "org.kde.filelight")
def filelight(i):
    i.fill(disc(48, 48, 9), NAVY)
    for a, b, colour in (0, 150, BLUE), (158, 250, PINK), (258, 352, ORANGE):
        i.line(arc(48, 48, 18.5, a, b), colour, 10, cap="butt")
    for a, b, colour in (0, 70, "#8ab9ff"), (76, 138, "#6da6fb"), (160, 215, "#f79ac5"), (260, 318, "#ffc986"):
        i.line(arc(48, 48, 31.5, a, b), colour, 10, cap="butt")


@app("#8590ae", "kmenuedit", "org.kde.kmenuedit")
def menueditor(i):
    for y, colour in (28, YELLOW), (48, "#7fe0d9"), (68, "#ff9cc7"):
        i.fill(rounded(20, y - 7, 14, 14, 4.5), colour)
        i.line(f"M45 {y}H74", WHITE, 6.5)


@app(YELLOW, "preferences-desktop-emoticons", "org.kde.plasma.emojier")
def emoji(i):
    i.fill(disc(33, 40, 5.5), NAVY)
    i.fill(disc(63, 40, 5.5), NAVY)
    i.fill("M26 54H70C73 54 74.3 56 73.5 58.5C70 69 60 76 48 76C36 76 26 69 22.5 58.5C21.7 56 23 54 26 54Z", NAVY)
    i.fill("M37 72.3C40 66.5 43.8 64.5 48 64.5C52.2 64.5 56 66.5 59 72.3C55.7 74.7 52 76 48 76C44 76 40.3 74.7 37 72.3Z", RED)


@app(NAVY, "utilities-terminal", "org.kde.konsole", "konsole")
def terminal(i):
    i.line("M23 32L39 48L23 64", WHITE, 7)
    i.line("M48 65H73", GREEN, 7)


@app(RED, "okular", "org.kde.okular")
def okular(i):
    i.fill("M46.5 30C39 24.5 29.5 23 19.5 24.5C17.5 24.8 16 26.3 16 28.5V66C16 68.5 18 70 20.5 69.7C30 68.7 39 70 46.5 75Z", WHITE)
    i.fill("M49.5 30C57 24.5 66.5 23 76.5 24.5C78.5 24.8 80 26.3 80 28.5V66C80 68.5 78 70 75.5 69.7C66 68.7 57 70 49.5 75Z", "#ffd6d3")
    i.line("M24 37C29 36.5 34 37.5 38.5 39.5M24 48C29 47.5 34 48.5 38.5 50.5", "#ff9d97", 4.5)


@app("#4a526e", "accessories-calculator", "org.kde.kcalc", "kcalc")
def calculator(i):
    i.fill(rounded(20, 17, 56, 17, 5.5), "#cfe3d4")
    i.line("M57 25.5H67", NAVY, 5)
    for y in 46, 60, 74:
        for x in 27, 41, 55, 69:
            i.fill(disc(x, y, 5.3), ORANGE if x == 69 else WHITE)


def note(i, dx=0, dy=0, k=1):
    place = f"translate({num(dx)} {num(dy)}) scale({num(k)})" if k != 1 else ""
    i.line("M41 66V33L69 27V60", WHITE, 6.5, place)
    i.line("M41 37L69 31", WHITE, 9, place)
    i.fill(rounded(24, 59, 20, 15, 7.5), WHITE, place)
    i.fill(rounded(52, 53, 20, 15, 7.5), WHITE, place)


@app(PINK, "elisa", "org.kde.elisa")
def elisa(i):
    note(i)


# ---- folders and the Trash ------------------------------------------------------
def folder(names, sign=None, front="#4d97ff", back="#2468d6"):
    icon = Icon()
    icon.fill("M12 16H33C35.7 16 37.3 17 39 19L42.5 23H84C89 23 92 26 92 31V70C92 75 89 78 84 78H12C7 78 4 75 4 70V24C4 19 7 16 12 16Z", back)
    icon.fill("M12 34H84C89 34 92 37 92 42V74C92 79 89 82 84 82H12C7 82 4 79 4 74V42C4 37 7 34 12 34Z", front)
    if sign:
        sign(icon)
    ICONS["places"][names[0]] = (icon.svg(), names[1:])
    return front


def documents(i):
    for y, x in (47, 64), (58, 64), (69, 51):
        i.line(f"M32 {y}H{x}", WHITE, 6)


def downloads(i):
    i.line("M48 44V68M37.5 58L48 68.5L58.5 58", WHITE, 6.5)


def pictures(i):
    i.fill(disc(62, 47.5, 5.2), WHITE)
    i.fill("M27 72L41 53.5C42.3 51.8 44.7 51.8 46 53.5L53 62.5L57 58C58.3 56.5 60.5 56.5 61.8 58L71 69.5"
           "C72.2 71.3 71.2 73.5 69 73.5H28.5C26.5 73.5 26 73.2 27 72Z", WHITE)


def music(i):
    note(i, 15.5, 25.5, .68)


def videos(i):
    i.fill("M40 47.5C40 45 42.5 43.5 44.7 44.8L61 55.3C63 56.6 63 59.4 61 60.7L44.7 71.2C42.5 72.5 40 71 40 68.5Z", WHITE)


def home(i):
    i.fill("M45.5 43.5C47 42.2 49 42.2 50.5 43.5L65.5 56.5C67.3 58.2 66.4 60.5 64 60.5H62.5V70.5C62.5 72.7 61.2 74 59 74"
           "H53V65.5C53 64.2 52.3 63.5 51 63.5H45C43.7 63.5 43 64.2 43 65.5V74H37C34.8 74 33.5 72.7 33.5 70.5V60.5H32"
           "C29.6 60.5 28.7 58.2 30.5 56.5Z", WHITE)


def desktop(i):
    i.fill(rounded(30, 43, 36, 23, 5), WHITE)
    i.line("M40 73.5H56", WHITE, 5.5)


def templates(i):
    i.line("M37 45H53L60 52V72H37Z", WHITE, 5.5)


def public(i):
    i.fill(disc(48, 50, 7), WHITE)
    i.fill("M34 74C34 65 40 60.5 48 60.5C56 60.5 62 65 62 74Z", WHITE)


def favourites(i):
    i.fill(star(48, 59.5, 15.5, 5, .5), WHITE)
    i.line(star(48, 59.5, 15.5, 5, .5), WHITE, 3)


def code(i):
    i.line("M39 48L29.5 58L39 68M57 48L66.5 58L57 68", WHITE, 6)


def network(i):
    i.line(disc(48, 58, 14.5), WHITE, 5)
    i.line("M34 58H62M48 44C40.5 52 40.5 64 48 72M48 44C55.5 52 55.5 64 48 72", WHITE, 4)


def locked(i):
    i.line("M41.5 56V50.5C41.5 46.8 44 44 48 44C52 44 54.5 46.8 54.5 50.5V56", WHITE, 5)
    i.fill(rounded(35, 55, 26, 19, 5), WHITE)


def cloud(i):
    i.fill("M37 72C30.5 72 26 67.8 26 62.3C26 57 30 53 35 52.7C37 47 42 43.5 48 43.5C55.5 43.5 61 48.5 62 55"
           "C67 55.3 70.5 58.8 70.5 63.3C70.5 68.3 66.5 72 61.5 72Z", WHITE)


def recent(i):
    i.line(disc(48, 58, 14.5), WHITE, 5.5)
    i.line("M48 50V58.5L54 62", WHITE, 5)


folder(["folder", "folder-open", "folder-blue", "folder-root"])
folder(["user-home", "folder-home"], home)
folder(["user-desktop", "folder-desktop"], desktop)
folder(["folder-documents", "folder-document", "folder-text", "folder-txt"], documents)
folder(["folder-download", "folder-downloads"], downloads)
folder(["folder-pictures", "folder-picture", "folder-image", "folder-images"], pictures)
folder(["folder-music", "folder-sound"], music)
folder(["folder-videos", "folder-video"], videos)
folder(["folder-templates"], templates)
folder(["folder-publicshare", "folder-public"], public)
folder(["folder-favorites", "folder-bookmark"], favourites)
folder(["folder-development", "folder-script", "folder-html"], code)
folder(["folder-network", "folder-remote"], network)
folder(["folder-locked", "folder-encrypted"], locked)
folder(["folder-cloud"], cloud)
folder(["folder-recent"], recent)
# The colours Dolphin offers for a folder.
for colour, front, back in (
        ("black", "#565d73", "#353a4c"), ("brown", "#c08a5c", "#8f5f38"), ("cyan", "#35c3d6", "#1a93a6"),
        ("green", "#42c866", "#249a45"), ("grey", "#a3abbd", "#737c92"), ("magenta", "#ee62a8", "#bd3a7d"),
        ("orange", "#ffa347", "#dd7a1c"), ("red", "#ff6b63", "#d3423b"), ("violet", "#9474f5", "#6a49cf"),
        ("yellow", "#ffcb3d", "#dda012")):
    folder([f"folder-{colour}"], None, front, back)


def trash(name, full):
    icon = Icon()
    if full:
        icon.fill("M29 26L36 7L54 12L50 26Z", "#ffd27a")
        icon.fill("M46 26L55 5L70 13L66 26Z", WHITE)
    icon.fill("M19.6 24H76.4L71.8 85C71.4 89.7 68.2 92 63.8 92H32.2C27.8 92 24.6 89.7 24.2 85Z", "#aab3c6")
    for rib in "M36 40L38 80", "M48 40V80", "M60 40L58 80":
        icon.line(rib, "#7b859d", 5)
    icon.fill(rounded(13, 19, 70, 10, 5), "#cdd3e0")
    if not full:
        icon.line("M39 17.5V16C39 14 40.5 12.5 42.5 12.5H53.5C55.5 12.5 57 14 57 16V17.5", "#aab3c6", 5)
    ICONS["places"][name] = (icon.svg(), ())


trash("user-trash", False)
trash("user-trash-full", True)
ICONS["mimetypes"]["inode-directory"] = (ICONS["places"]["folder"][0], ())


def main():
    components = Path(__file__).resolve().parents[1] / "components"
    out = Path(sys.argv[1]) if len(sys.argv) > 1 else components / "pacos-icons"
    for kind, icons in ICONS.items():
        shutil.rmtree(out / kind, ignore_errors=True)
        (out / kind).mkdir(parents=True)
        for name, (svg, aliases) in icons.items():
            (out / kind / f"{name}.svg").write_text(svg)
            for alias in aliases:
                os.symlink(f"{name}.svg", out / kind / f"{alias}.svg")
    if len(sys.argv) == 1:  # both Docks have the launchpad's icon built in
        (components / "local.pacos.dock/contents/images/launchpad.svg").write_text(ICONS["apps"]["pacos-launchpad"][0])
    print(f"{sum(len(icons) for icons in ICONS.values())} icons, "
          f"{sum(1 + len(a) for icons in ICONS.values() for _, a in icons.values())} names, in {out}")


if __name__ == "__main__":
    main()
