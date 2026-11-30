#version 440
// GLORY wallpaper change: "colonies". Seeds land at random places and moments and eat through the old
// wallpaper in crisp 4 px cells along ragged organic fronts; each freshly flipped cell burns for an instant in
// the new palette's most vivid colour, a thin glow rides the front, and now and then a spark jumps ahead.
// The arrival time of every cell is computed here from noise, so no precomputed map or helper is needed.
// Every extra effect is scaled by sin(pi t): exactly zero at both ends, so the hand-over cannot show.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float t;        // 0..1, linear in time
    float sw;       // output size, px
    float sh;
    float glow;     // 0..1
    float seed;     // different every change
    float cell;     // cell size, px
    vec4 ember;     // most vivid colour of the new palette
} u;
layout(binding = 1) uniform sampler2D oldTex;
layout(binding = 2) uniform sampler2D newTex;

const float PI = 3.14159265;
float hash21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7)) + u.seed * 13.17) * 43758.5453); }
vec2 hash22(vec2 p) { return vec2(hash21(p), hash21(p + 17.31)); }
float noise(vec2 p) {
    vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash21(i), hash21(i + vec2(1, 0)), f.x), mix(hash21(i + vec2(0, 1)), hash21(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { float a = 0.5, s = 0.0; for (int i = 0; i < 4; i++) { s += a * noise(p); p = p * 2.07 + 3.1; a *= 0.5; } return s; }
float escena(float x) { x = clamp(x, 0.0, 1.0); return x * x * (3.0 - 2.0 * x); }

// When does the cell at screen position `uv` flip? 0 = first, ~1 = last.
float arrival(vec2 uv) {
    float asp = u.sw / u.sh;
    vec2 p = vec2(uv.x * asp, uv.y);
    float best = 9.0;
    for (int i = 0; i < 7; i++) {
        vec2 h = hash22(vec2(float(i) * 3.7, 1.3));
        vec2 c = vec2(h.x * asp, h.y);
        float delay = hash21(vec2(float(i), 9.1)) * 0.38;
        float reach = 0.55 + 0.45 * hash21(vec2(float(i), 4.4));
        float d = length(p - c) / reach;
        // ragged, organic front: distance warped by noise
        d *= 0.72 + 0.56 * fbm(p * 5.0 + float(i) * 7.7);
        best = min(best, delay + d * 0.62);
    }
    // small per-cell jitter so the edge is crisp but never a clean curve
    return best;
}

void main() {
    vec2 uv = qt_TexCoord0;
    vec2 grid = vec2(u.sw, u.sh) / u.cell;
    vec2 cuv = (floor(uv * grid) + 0.5) / grid;
    float a = arrival(cuv) + 0.015 * (hash21(floor(uv * grid)) - 0.5);

    const float LIFE = 0.07;
    float energy = sin(PI * u.t);
    float T = escena(u.t) * (1.28 + LIFE) - 0.03;   // front position; > max arrival at t=1
    vec3 oldc = texture(oldTex, uv).rgb;
    vec3 c;
    vec3 hot = mix(u.ember.rgb, vec3(1.0), 0.18);
    float flick = hash21(floor(uv * grid) + 5.0);
    if (a > T) {
        c = oldc;
        float ahead = a - T;
        if (flick > 0.985 && ahead < 0.03) c = mix(c, hot, (1.0 - ahead / 0.03) * 0.8 * u.glow);   // spark ahead of the front
    } else {
        vec2 zuv = 0.5 + (uv - 0.5) / (1.0 + 0.025 * (1.0 - escena(u.t)));   // the new image settles from a touch closer
        c = texture(newTex, zuv).rgb;
        float life = clamp((T - a) / LIFE, 0.0, 1.0);
        float burn = (1.0 - life) * (1.0 - life);
        c = mix(c, hot, burn * (0.5 + 0.5 * flick) * 0.85 * u.glow);
    }
    c += u.ember.rgb * 0.18 * u.glow * energy * exp(-abs(a - T) / 0.012);
    fragColor = vec4(clamp(c, 0.0, 1.0), 1.0) * u.qt_Opacity;
}
