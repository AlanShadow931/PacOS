// SPDX-FileCopyrightText: 2018, 2021 Vlad Zahorodnii <vlad.zahorodnii@kde.org>
// SPDX-FileCopyrightText: 2026 AlanShadow931
// SPDX-License-Identifier: GPL-2.0-or-later
//
// How windows appear and go, like those of macOS. Which windows take part, and
// how the effect keeps out of the way of others, follows KWin's Scale effect.
"use strict";

// Times in milliseconds, before the animation speed of System Settings.
const motions = {
    // Solid early, then it settles into its size.
    window: {
        open: { from: 0.86, time: 280, curve: QEasingCurve.OutCubic, fade: 90 },
        close: { to: 0.94, time: 180, curve: QEasingCurve.OutQuad }
    },
    // Pops up a little beyond its size, and goes at once.
    question: {
        open: { from: 0.8, time: 320, curve: QEasingCurve.OutBack, fade: 90 },
        close: { to: 0.96, time: 140, curve: QEasingCurve.OutQuad }
    }
};

// These have effects of their own.
const others = ["ksmserver ksmserver", "ksmserver-logout-greeter ksmserver-logout-greeter", "ksplashqml ksplashqml"];
const passwords = "polkit-kde-authentication-agent-1";

function takesPart(window) {
    // Plasma's panels and popups move by themselves; its dialogs are windows
    // like any other, and only they have a title bar.
    if (window.windowClass == "plasmashell plasmashell" || window.windowClass == "plasmashell org.kde.plasmashell") {
        return window.hasDecoration;
    }
    // Spectacle freezes the screen with a window of the same size.
    if (others.includes(window.windowClass)
            || (window.windowClass == "spectacle org.kde.spectacle" && window.tag == "region-editor")) {
        return false;
    }
    if (window.hasDecoration) {
        return true;
    }
    if (window.popupWindow || window.lockScreen || window.outline || !window.managed) {
        return false;
    }
    return window.normalWindow || window.dialog;
}

function motionOf(window) {
    return window.modal || window.dialog || window.windowClass.includes(passwords) ? motions.question : motions.window;
}

// Glass stays blurred while the window is drawn smaller or see-through.
function keepGlass(window, on) {
    window.setData(Effect.WindowForceBackgroundContrastRole, on ? true : null);
    window.setData(Effect.WindowForceBlurRole, on ? true : null);
}

function stop(window, name) {
    if (window[name]) {
        cancel(window[name]);
        delete window[name];
    }
}

effects.windowAdded.connect(window => {
    if (effects.hasActiveFullScreenEffect || !window.visible || !takesPart(window)
            || effect.isGrabbed(window, Effect.WindowAddedGrabRole)) {
        return;
    }
    const open = motionOf(window).open;
    keepGlass(window, true);
    window.pacosOpening = animate({
        window: window,
        duration: animationTime(open.time),
        curve: open.curve,
        animations: [
            { type: Effect.Scale, from: open.from },
            { type: Effect.Opacity, from: 0, duration: animationTime(open.fade), curve: QEasingCurve.Linear }
        ]
    });
});

effects.windowClosed.connect(window => {
    if (effects.hasActiveFullScreenEffect || !window.visible || window.skipsCloseAnimation || !takesPart(window)
            || effect.isGrabbed(window, Effect.WindowClosedGrabRole)) {
        return;
    }
    stop(window, "pacosOpening");
    const close = motionOf(window).close;
    keepGlass(window, true);
    window.pacosClosing = animate({
        window: window,
        duration: animationTime(close.time),
        curve: close.curve,
        animations: [
            { type: Effect.Scale, to: close.to },
            { type: Effect.Opacity, to: 0 }
        ]
    });
});

// Another effect takes the window over.
effects.windowDataChanged.connect((window, role) => {
    const name = role == Effect.WindowAddedGrabRole ? "pacosOpening"
        : role == Effect.WindowClosedGrabRole ? "pacosClosing" : "";
    if (name && window[name] && effect.isGrabbed(window, role)) {
        stop(window, name);
        keepGlass(window, false);
    }
});

// The fade may end earlier; the glass can go back once the size is right.
effect.animationEnded.connect((window, id) => {
    for (const name of ["pacosOpening", "pacosClosing"]) {
        if (window[name] && window[name][0] == id) {
            delete window[name];
            keepGlass(window, false);
        }
    }
});
