// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once

class QWindow;

// The glass of PacOS alerts, after the settings of the window decoration (its
// corner radius) and of the Dock (transparency and highlight).
struct Glass {
    int radius = 22;
    double opacity = 0.8;
    double highlight = 1;
    static Glass current();
};

// Blurs what is behind the window, within its rounded corners.
void blurBehind(QWindow *window, int radius);
// Gives it the shadow of the PacOS window decoration.
void castShadow(QWindow *window, int radius);
