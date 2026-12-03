#version 440
// GLORY — Orbital Rings procedural world. Concentric glowing arcs + drifting particles, audio-reactive.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 colA;
    vec4 colB;
    vec4 colC;
    vec4 colD;
    vec4 geo;
    vec4 misc;
    vec4 planet;
    vec4 sun;
    vec4 audio;
} u;

float hash21(vec2 p) { vec3 p3 = fract(vec3(p.xyx) * 0.1031); p3 += dot(p3, p3.yzx + 33.33); return fract((p3.x + p3.y) * p3.z); }

void main() {
    vec2 uv = qt_TexCoord0;
    vec2 world = u.geo.xy + uv * u.geo.zw;
    float t = u.misc.x;
    float beat = clamp(u.audio.x, 0.0, 1.0);

    vec2 center = u.planet.xy;
    vec2 d = world - center;
    float dist = length(d);
    float ang = atan(d.y, d.x);

    vec3 col = mix(u.colA.rgb * 0.55, u.colB.rgb * 0.32, smoothstep(0.0, 1.0, uv.y));

    // Soft central glow
    float core = exp(-dist / (280.0 + 90.0 * beat));
    col += mix(u.colC.rgb, u.colD.rgb, 0.5) * core * (0.42 + 0.3 * beat);

    // Concentric rotating orbital arcs
    for (int i = 0; i < 6; i++) {
        float fi = float(i);
        float radius = 220.0 + fi * 175.0 + beat * (18.0 + fi * 4.0);
        float thick = 3.5 + mod(fi, 2.0) * 2.0;
        float ring = exp(-abs(dist - radius) / thick);
        float spin = t * (0.14 - fi * 0.022) * (mod(fi, 2.0) == 0.0 ? 1.0 : -1.0);
        float arc = smoothstep(-0.35, 0.85, sin((ang + spin) * (1.0 + mod(fi, 3.0))));
        vec3 rc = mix(u.colB.rgb, u.colD.rgb, fi / 5.0);
        col += rc * ring * (0.28 + 0.72 * arc) * (0.55 + 0.45 * beat);
    }

    // Subtle starfield
    vec2 sg = (world / 2000.0) * 52.0;
    vec2 sid = floor(sg), sf = fract(sg) - 0.5;
    float h = hash21(sid);
    if (h > 0.94) {
        float star = smoothstep(0.22, 0.0, length(sf));
        col += u.colD.rgb * star * (0.5 + 0.5 * sin(t * 2.0 + h * 40.0));
    }

    col *= (1.0 - u.misc.y * 0.42);
    fragColor = vec4(col, 1.0) * u.qt_Opacity;
}
