#version 440
// GLORY — Synth Horizon procedural world. Perspective grid + banded sun/moon, audio-reactive.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 colA;    // deep sky
    vec4 colB;    // grid / accent
    vec4 colC;    // horizon glow
    vec4 colD;    // sun / highlights
    vec4 geo;     // xy: output origin in layout px, zw: output size px
    vec4 misc;    // x: time (s), y: dim (0..1), z: hero (0/1), w: density
    vec4 planet;
    vec4 sun;
    vec4 audio;   // x: bass avg, yzw: band levels
} u;

float hash21(vec2 p) { vec3 p3 = fract(vec3(p.xyx) * 0.1031); p3 += dot(p3, p3.yzx + 33.33); return fract((p3.x + p3.y) * p3.z); }

void main() {
    vec2 uv = qt_TexCoord0;
    vec2 world = u.geo.xy + uv * u.geo.zw;
    float t = u.misc.x;
    float beat = clamp(u.audio.x, 0.0, 1.0);
    float horizon = 0.56;

    // Sky above horizon
    float skyT = clamp(uv.y / horizon, 0.0, 1.0);
    vec3 col = mix(u.colA.rgb * 0.65, mix(u.colC.rgb * 0.55, u.colB.rgb * 0.45, 0.4), pow(skyT, 2.2));

    // Faint stars near zenith
    vec2 sg = (world / 2200.0) * 44.0;
    vec2 sid = floor(sg), sf = fract(sg);
    float star = step(0.92, hash21(sid)) * smoothstep(0.08, 0.0, length(sf - 0.5)) * (1.0 - smoothstep(0.15, 0.55, uv.y));
    col += u.colD.rgb * star * 0.8;

    // Banded sun/moon centered per-viewport (strongest on hero, subtle elsewhere)
    vec2 sunPos = vec2(0.5, horizon - 0.14);
    vec2 dp = (uv - sunPos) * vec2(u.geo.z / max(1.0, u.geo.w), 1.0);
    float sr = 0.19 + 0.012 * beat;
    float sd = length(dp);
    float disc = smoothstep(sr + 0.004, sr - 0.004, sd) * step(uv.y, horizon);
    float stripes = smoothstep(-0.2, 0.2, sin(uv.y * 120.0 - t * 1.4)) * smoothstep(horizon - 0.16, horizon, uv.y);
    float sunMask = disc * (1.0 - 0.85 * stripes);
    vec3 sunCol = mix(u.colD.rgb, u.colC.rgb, clamp((uv.y - (horizon - 0.33)) / 0.33, 0.0, 1.0));
    col = mix(col, sunCol * 1.25, sunMask);
    col += u.colC.rgb * exp(-sd * 5.0) * 0.35 * step(uv.y, horizon);

    // Horizon laser bloom
    float horGlow = exp(-abs(uv.y - horizon) * 32.0) * (0.85 + 0.65 * beat);
    col += mix(u.colB.rgb, u.colD.rgb, 0.4) * horGlow;

    // Perspective neon ground below horizon
    if (uv.y > horizon) {
        float py = max(0.004, uv.y - horizon);
        float depth = 0.18 / py;
        float px = (world.x - 4500.0) / 1400.0 * depth;
        float pz = depth + t * 1.35;

        vec2 g = abs(fract(vec2(px, pz) - 0.5) - 0.5) / (fwidth(vec2(px, pz)) + 0.001);
        float line = 1.0 - min(min(g.x, g.y), 1.0);
        float fade = smoothstep(0.0, 0.12, py) * exp(-depth * 0.12);
        vec3 ground = u.colA.rgb * 0.35;
        vec3 gridCol = mix(u.colB.rgb, u.colD.rgb, 0.3 + 0.4 * beat);
        col = mix(ground, gridCol * (1.1 + 0.6 * beat), clamp(line * fade, 0.0, 1.0));
    }

    col *= mix(1.0, 0.86, u.misc.y);
    fragColor = vec4(col, 1.0) * u.qt_Opacity;
}
