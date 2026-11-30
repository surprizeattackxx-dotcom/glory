#version 440
// Versioned filename on purpose: Qt caches compiled shaders by URL, so a changed
// shader must get a new name (bump vN) or the old pipeline keeps being used.
// Outline-first transition shader adapted from Diego Malagrida's wallfx.frag
// (pocket-dots, GPL-3.0): https://github.com/diegoMalagrida/pocket-dots
// Original implementation: character contour draw, inward fill, then outward
// environment reveal. The outline itself is quiet and palette-coloured.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float t;
    float mode;
    float sw;
    float sh;
    float fw;
    float fh;
    float lw;
    float lh;
    float glow;
    float lineW;
    float sdRange;
    float seed;
    vec4 cropOld;
    vec4 cropNew;
    vec4 ember;
    vec4 ink;
};
layout(binding = 1) uniform sampler2D oldTex;
layout(binding = 2) uniform sampler2D newTex;
layout(binding = 3) uniform sampler2D fieldTex;
layout(binding = 4) uniform sampler2D lineTex;
const float PI = 3.14159265;
const float CELL = 4.0;
float escena(float x) { x = clamp(x, 0.0, 1.0); return x * x * (3.0 - 2.0 * x); }
float luma(vec3 c) { return dot(c, vec3(0.299, 0.587, 0.114)); }
vec2 cam(vec2 uv, float z) { return 0.5 + (uv - 0.5) / z; }
vec3 oldAt(vec2 uv) { return texture(oldTex, cropOld.xy + uv * cropOld.zw).rgb; }
vec2 newUv(vec2 uv, float z) { return cropNew.xy + cam(uv, z) * cropNew.zw; }

// 16-bit surface in lineTex G (high byte), B (low byte), interpolated by hand.
float s16(vec2 texel) {
    texel = clamp(texel, vec2(0.0), vec2(lw, lh) - 1.0);
    vec4 f = texture(lineTex, (texel + 0.5) / vec2(lw, lh));
    return (floor(f.g * 255.0 + 0.5) * 256.0 + floor(f.b * 255.0 + 0.5)) / 65535.0;
}
float surface(vec2 tuv) {
    vec2 p = tuv * vec2(lw, lh) - 0.5, i = floor(p), f = fract(p);
    return mix(mix(s16(i), s16(i + vec2(1.0, 0.0)), f.x),
               mix(s16(i + vec2(0.0, 1.0)), s16(i + vec2(1.0, 1.0)), f.x), f.y);
}

vec3 outline(vec2 uv) {
    float zCh = 1.0 + 0.03 * (1.0 - escena(t));
    float zBg = 1.0 + 0.015 * (1.0 - escena(t));
    vec4 f = texture(fieldTex, newUv(uv, zCh));
    float sdPx = (f.b * 2.0 - 1.0) * sdRange * sw * zCh / (fw * cropNew.z);
    float inside = clamp(0.5 - sdPx / max(fwidth(sdPx), 1e-3), 0.0, 1.0);
    float back = escena(t / 0.18);
    vec3 st = oldAt(uv);
    st = mix(st, vec3(luma(st)), 0.25 * back) * (1.0 - 0.2 * back);
    vec2 grid = vec2(sw, sh) / CELL;
    vec2 cuv = (floor(uv * grid) + 0.5) / grid;
    float Ti = escena((t - 0.32) / 0.32) * 1.02 - 0.01;
    vec3 cIn = texture(fieldTex, newUv(cuv, zCh)).g <= Ti
        ? texture(newTex, newUv(uv, zCh)).rgb : st;
    float To = escena((t - 0.45) / 0.50) * 1.02 - 0.01;
    vec3 cOut = surface(newUv(cuv, zBg)) <= To
        ? texture(newTex, newUv(uv, zBg)).rgb : st;
    vec3 c = mix(cOut, cIn, inside);
    float drawP = escena((t - 0.02) / 0.33);
    float lp = texture(lineTex, newUv(uv, zCh)).r;
    float fade = 1.0 - escena((t - 0.50) / 0.25);
    if (lp > 0.0 && lp <= drawP && fade > 0.0) {
        float aa = max(fwidth(sdPx), 1e-3);
        float d = abs(sdPx) - lineW * 0.5;
        float core = clamp(0.5 - d / aa, 0.0, 1.0);
        // soft halo so the contour reads as a silhouette, not a stray line
        float halo = exp(-max(abs(sdPx) - lineW * 0.5, 0.0) / (lineW * 2.5));
        // the pen tip is brighter
        float tip = 1.0 - smoothstep(0.0, 0.06, drawP - lp);
        c = mix(c, ink.rgb, clamp(core * 0.95 + halo * 0.35 + tip * halo * 0.4, 0.0, 1.0) * fade);
    }
    return c;
}
void main() {
    vec3 c = outline(qt_TexCoord0);
    fragColor = vec4(clamp(c, 0.0, 1.0), 1.0) * qt_Opacity;
}
