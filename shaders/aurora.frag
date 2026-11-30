#version 440
// GLORY — Aurora Sky procedural world. Shared across all monitors via layout coordinates.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 colA;    // deep night sky
    vec4 colB;    // primary aurora curtain
    vec4 colC;    // secondary ribbon
    vec4 colD;    // starlight / highlight
    vec4 geo;     // xy: output origin in layout px, zw: output size px
    vec4 misc;    // x: time (s), y: dim (0..1), z: hero (0/1), w: density
    vec4 planet;
    vec4 sun;
    vec4 audio;   // x: bass avg, yzw: band levels
} u;

float hash21(vec2 p) { vec3 p3 = fract(vec3(p.xyx) * 0.1031); p3 += dot(p3, p3.yzx + 33.33); return fract((p3.x + p3.y) * p3.z); }
vec2 hash22(vec2 p) { vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973)); p3 += dot(p3, p3.yzx + 33.33); return fract((p3.xx + p3.yz) * p3.zy); }

float noise2(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash21(i), hash21(i + vec2(1, 0)), f.x),
               mix(hash21(i + vec2(0, 1)), hash21(i + vec2(1, 1)), f.x), f.y);
}

float fbm(vec2 p) {
    float a = 0.5, s = 0.0;
    for (int i = 0; i < 5; i++) { s += a * noise2(p); p = p * 2.03 + vec2(7.1, 13.3); a *= 0.5; }
    return s;
}

vec3 stars(vec2 q, float scale, float seed, float t) {
    vec2 g = q * scale;
    vec2 id = floor(g), f = fract(g);
    vec2 h = hash22(id + seed);
    float present = step(0.45, hash21(id * 1.7 + seed));
    float d = length(f - (0.2 + 0.6 * h));
    float mag = pow(hash21(id + seed * 2.9), 5.0);
    float tw = 0.65 + 0.35 * sin(t * (1.2 + 2.4 * h.x) + h.y * 6.283);
    return u.colD.rgb * smoothstep(0.015 + 0.04 * mag, 0.0, d) * (0.2 + 0.8 * mag) * present * tw;
}

void main() {
    vec2 world = u.geo.xy + qt_TexCoord0 * u.geo.zw;
    vec2 q = world / 2400.0;
    float t = u.misc.x;
    float beat = clamp(u.audio.x, 0.0, 1.0);

    // Night sky gradient with subtle horizon mist
    float vert = clamp(qt_TexCoord0.y, 0.0, 1.0);
    vec3 sky = mix(u.colA.rgb * 0.72, mix(u.colA.rgb, u.colC.rgb * 0.28, 0.45), pow(vert, 1.8));
    sky += stars(q, 28.0, 1.0, t) * 0.7;
    sky += stars(q, 52.0, 9.0, t) * 0.45;

    // Flowing aurora curtains
    float wave1 = sin(q.x * 3.1 + t * 0.14 + fbm(vec2(q.x * 1.4, t * 0.05)) * 4.5);
    float band1 = exp(-abs(qt_TexCoord0.y - (0.36 + 0.14 * wave1)) * 7.0);
    float ray1 = fbm(vec2(q.x * 6.5 - t * 0.08, qt_TexCoord0.y * 1.4 - t * 0.04));
    float c1 = band1 * smoothstep(0.25, 0.85, ray1) * (0.85 + 0.55 * beat);

    float wave2 = cos(q.x * 2.3 - t * 0.10 + fbm(vec2(q.x * 1.9 + 4.0, t * 0.04)) * 3.8);
    float band2 = exp(-abs(qt_TexCoord0.y - (0.50 + 0.12 * wave2)) * 8.5);
    float ray2 = fbm(vec2(q.x * 8.2 + t * 0.06, qt_TexCoord0.y * 1.8));
    float c2 = band2 * smoothstep(0.3, 0.9, ray2) * (0.75 + 0.45 * beat);

    vec3 col = sky;
    col += mix(u.colB.rgb, u.colD.rgb, 0.4) * c1 * 0.95;
    col += mix(u.colC.rgb, u.colB.rgb, 0.35) * c2 * 0.75;

    // Gentle distant mountain silhouette at bottom edge
    float ridge = 0.87 + 0.04 * fbm(vec2(q.x * 4.2, 1.7)) + 0.02 * sin(q.x * 8.0);
    float ground = smoothstep(ridge - 0.008, ridge + 0.008, qt_TexCoord0.y);
    col = mix(col, u.colA.rgb * 0.35, ground * 0.92);

    col *= mix(1.0, 0.86, u.misc.y);
    fragColor = vec4(col, 1.0) * u.qt_Opacity;
}
