// SPDX-FileCopyrightText: 2026 AlanShadow931
// SPDX-License-Identifier: GPL-2.0-or-later
//
// Minimized windows pour into their Dock icon, and restored ones out of it,
// like the genie effect of macOS. The shape is made in shaders/genie_core.frag;
// this script works out where the window, the icon and the way between them are.
"use strict";

// In milliseconds, before the animation speed of System Settings.
const time = 450;

let shader = 0;
try {
    shader = effect.addFragmentShader(Effect.MapTexture, "genie.frag");
} catch (error) {
    print("PacOS Genie: no shader, windows only shrink into their icon.", error);
}

const Bottom = 0, Top = 1, Left = 2, Right = 3;

function overlap(a, b) {
    return a.x < b.x + b.width && b.x < a.x + a.width && a.y < b.y + b.height && b.y < a.y + a.height;
}

// The window's icon, the screen it is on and the edge of that screen its Dock
// or panel stands at.
function destination(window) {
    const icon = window.iconGeometry;
    if (!(icon.width > 0 && icon.height > 0)) {
        // No icon anywhere: straight down, out of the screen.
        const screen = window.screen.geometry, middle = window.geometry.x + window.geometry.width / 2;
        return { icon: { x: middle - 32, y: screen.y + screen.height, width: 64, height: 0 }, screen: screen, edge: Bottom };
    }
    const dock = effects.stackingOrder.find(other => other.dock && overlap(other.geometry, icon));
    const screen = (dock || window).screen.geometry;
    const fromTop = icon.y + icon.height / 2 - screen.y, fromLeft = icon.x + icon.width / 2 - screen.x;
    const fromBottom = screen.height - fromTop, fromRight = screen.width - fromLeft;
    const upright = dock ? dock.geometry.height > dock.geometry.width
                         : Math.min(fromLeft, fromRight) < Math.min(fromTop, fromBottom);
    const edge = upright ? (fromLeft < fromRight ? Left : Right) : (fromTop < fromBottom ? Top : Bottom);
    return { icon: icon, screen: screen, edge: edge };
}

// Lengths along the way to the edge, from 0 at the window's far side.
function way(window) {
    const { icon, screen, edge } = destination(window);
    const whole = window.expandedGeometry, frame = window.geometry;
    const upright = edge == Left || edge == Right;
    const near = r => edge == Bottom ? r.y : edge == Top ? -(r.y + r.height) : edge == Left ? -(r.x + r.width) : r.x;
    const far = r => near(r) + (upright ? r.width : r.height);
    const start = near(whole);
    // Half way into the icon, which hides the end. But a window that lies over
    // the Dock's place, as one does whose Dock is hidden, goes on to the
    // screen's edge.
    let target = far(frame) <= near(icon) ? (near(icon) + far(icon)) / 2 : Math.max(far(screen), far(frame));
    target = Math.max(target - start, 1);
    const length = Math.max(target, far(whole) - start);
    const low = r => upright ? r.y : r.x, high = r => upright ? r.y + r.height : r.x + r.width;
    const first = Math.min(low(whole), low(icon)), breadth = Math.max(high(whole), high(icon)) - first;
    const area = upright
        ? { x: edge == Right ? start : -start - length, y: first, width: length, height: breadth }
        : { x: first, y: edge == Bottom ? start : -start - length, width: breadth, height: length };
    return {
        area: area,
        parts: {
            edge: edge,
            size: (far(whole) - start) / length,
            target: target / length,
            left: (low(whole) - first) / breadth,
            right: (high(whole) - first) / breadth,
            neckLeft: (low(icon) - first) / breadth,
            neckRight: (high(icon) - first) / breadth
        }
    };
}

function still(type, x, y) {
    return { type: type, from: { value1: x, value2: y }, to: { value1: x, value2: y } };
}

// The way there; backwards it is the way back.
function pour(window) {
    const { area, parts } = way(window);
    const whole = window.expandedGeometry, frame = window.geometry;
    // KWin paints the window on its own rectangle, so that one is laid over the
    // whole way. KWin scales it around the middle of the frame.
    const sx = area.width / whole.width, sy = area.height / whole.height;
    const animations = [
        still(Effect.Scale, sx, sy),
        still(Effect.Translation,
              area.x - frame.x - (whole.x - frame.x) * sx - (1 - sx) * frame.width / 2,
              area.y - frame.y - (whole.y - frame.y) * sy - (1 - sy) * frame.height / 2)
    ];
    // As animations and not once for the shader, each of several windows on
    // their way has its own.
    for (const name in parts) {
        animations.push({ type: Effect.ShaderUniform, fragmentShader: shader, uniform: name, from: parts[name], to: parts[name] });
    }
    animations.push({ type: Effect.ShaderUniform, fragmentShader: shader, uniform: "progress", from: 0, to: 1 });
    return animations;
}

// Without a shader: the window shrinks into the icon.
function shrink(window) {
    const { icon } = destination(window), frame = window.geometry;
    return [
        { type: Effect.Size, from: { value1: frame.width, value2: frame.height }, to: { value1: icon.width, value2: icon.height } },
        { type: Effect.Translation, from: { value1: 0, value2: 0 },
          to: { value1: icon.x + icon.width / 2 - frame.x - frame.width / 2, value2: icon.y + icon.height / 2 - frame.y - frame.height / 2 } },
        { type: Effect.Opacity, from: 1, to: 0 }
    ];
}

function move(window, away) {
    if (effects.hasActiveFullScreenEffect) {
        return;
    }
    // Clicked again on the way: it turns round where it is.
    if (window.pacosGenie) {
        if (redirect(window.pacosGenie, away == window.pacosGenieAway ? Effect.Forward : Effect.Backward)) {
            return;
        }
        cancel(window.pacosGenie);
    }
    const animations = shader ? pour(window) : shrink(window);
    if (!away) {
        for (const animation of animations) {
            [animation.from, animation.to] = [animation.to, animation.from];
        }
    }
    window.pacosGenieAway = away;
    window.pacosGenie = animate({
        window: window,
        duration: animationTime(time),
        curve: shader ? QEasingCurve.Linear : away ? QEasingCurve.InCubic : QEasingCurve.OutCubic,
        keepAlive: false,
        animations: animations
    });
}

function watch(window) {
    window.minimizedChanged.connect(() => move(window, window.minimized));
}

effects.windowAdded.connect(watch);
for (const window of effects.stackingOrder) {
    watch(window);
}
