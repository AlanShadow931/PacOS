#version 140
// SPDX-License-Identifier: GPL-2.0-or-later
//
// Draws a window on its way to its icon. The area painted holds the window at
// one end and the icon at the other. First two half sine waves bend the sides
// in, to the icon's width; then the window slides along between them. Lines
// across the way are only narrowed, never stretched.
#include "colormanagement.glsl"

uniform sampler2D sampler;
uniform vec4 modulation;
// How far it is, from 0 at the window to 1 in the icon.
uniform float progress;
// The screen edge the icon is at: 0 bottom, 1 top, 2 left, 3 right.
uniform float edge;
// Parts of the area, along the way: how long the window is, and where it ends.
uniform float size;
uniform float target;
// And across it: the sides of the window and of the icon.
uniform float left;
uniform float right;
uniform float neckLeft;
uniform float neckRight;

in vec2 texcoord0;
out vec4 fragColor;

void main(void)
{
    vec2 p = vec2(texcoord0.x, 1.0 - texcoord0.y);
    float along = edge < 0.5 ? p.y : edge < 1.5 ? 1.0 - p.y : edge < 2.5 ? 1.0 - p.x : p.x;
    float across = edge < 1.5 ? p.x : p.y;

    float bend = smoothstep(0.0, 0.4, progress);
    float slide = smoothstep(0.3, 1.0, progress);
    float wave = bend * (0.5 - 0.5 * cos(3.14159265 * min(along / target, 1.0)));
    float from = mix(left, neckLeft, wave);
    float to = mix(right, neckRight, wave);
    float u = (across - from) / (to - from);
    float v = (along - slide * target) / size;
    float pixel = fwidth(u);

    vec4 colour = vec4(0.0);
    if (v >= 0.0 && v <= 1.0 && u > -pixel && u < 1.0 + pixel && along <= mix(1.0, target, bend)) {
        // Many of the window's pixels share one here; more samples, less flicker.
        ivec2 texels = textureSize(sampler, 0);
        int samples = int(clamp(pixel * float(edge < 1.5 ? texels.x : texels.y) / 1.5, 4.0, 16.0));
        for (int i = 0; i < samples; ++i) {
            float s = u + ((float(i) + 0.5) / float(samples) - 0.5) * pixel;
            if (s < 0.0 || s > 1.0)
                continue;
            vec2 at = edge < 0.5 ? vec2(s, v) : edge < 1.5 ? vec2(s, 1.0 - v) : edge < 2.5 ? vec2(1.0 - v, s) : vec2(v, s);
            colour += texture(sampler, vec2(at.x, 1.0 - at.y));
        }
        colour /= float(samples);
    }

    colour = encodingToNits(colour, sourceNamedTransferFunction, sourceTransferFunctionParams.x, sourceTransferFunctionParams.y);
    colour.rgb = (colorimetryTransform * vec4(colour.rgb, 1.0)).rgb;
    colour *= modulation;
    colour.rgb = doTonemapping(colour.rgb);
    fragColor = nitsToDestinationEncoding(colour);
}
