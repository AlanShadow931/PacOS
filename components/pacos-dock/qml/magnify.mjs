// SPDX-License-Identifier: GPL-3.0-or-later
// Magnification as on macOS: the plate opens once, to a width that does not
// depend on the pointer, and only the icons move on it.

// How much each icon grows, from 0 to 1, with the wave's middle at `at`.
function wave(centers, at, reach) {
    return centers.map(c => {
        const d = Math.min(1, Math.abs(at - c) / reach)
        return (1 - d * d) * (1 - d * d)
    })
}

function sum(values) { return values.reduce((a, b) => a + b, 0) }

// Where the rising function f reaches 0 between a and b (Illinois method).
function solve(f, a, b, tolerance) {
    let fa = f(a), fb = f(b), side = 0
    if (fa >= 0) return a
    if (fb <= 0) return b
    for (let i = 0; i < 40 && b - a > tolerance; ++i) {
        const x = (a * fb - b * fa) / (fb - fa), fx = f(x)
        if (Math.abs(fx) < tolerance) return x
        if (fx < 0) { a = x; fa = fx; if (side === -1) fb /= 2; side = -1 }
        else { b = x; fb = fx; if (side === 1) fa /= 2; side = 1 }
    }
    return (a + b) / 2
}

// Sizes of the icons. `centers` are their centres in the row at rest, which
// is `width` wide; `reach` is how far the wave goes; `pointer` is measured
// from the middle of the plate. `amount` goes from 0, at rest, to 1.
export function iconSizes(centers, width, base, peak, reach, pointer, amount) {
    if (centers.length === 0 || peak <= base || amount <= 0) return centers.map(() => base)
    // The growth of the whole row, the same wherever the pointer is. Near an
    // end the wave reaches further inwards to make up for what is cut off.
    const total = sum(wave(centers, width / 2, reach))
    function weights(at) {
        const r = solve(r => sum(wave(centers, at, r)) - total, reach / 4, reach * 16, 1e-4)
        const w = wave(centers, at, r), s = sum(w)
        return w.map(v => v * total / s)
    }
    const grow = (peak - base) * amount
    // The wave's middle is the point of the row at rest that ends up under
    // the pointer, so the icon there is the largest.
    const target = pointer + (width + grow * total) / 2
    const at = solve(at => {
        const w = weights(at)
        let x = at
        centers.forEach((c, i) => { x += grow * w[i] * Math.max(0, Math.min(1, (at - c) / base + 0.5)) })
        return x - target
    }, 0, width, 1e-3)
    return weights(at).map(w => base + grow * w)
}
