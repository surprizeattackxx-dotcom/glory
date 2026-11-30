#version 440
// GLORY — "depth" pass over the resting wallpaper of one output.
// Uses the character cut-out (field map B = signed distance to the character edge)
// to draw things BEHIND the character: a big clock layer, falling snow/rain/dust,
// a bass pulse and a soft rim glow. Also the focus blur/dim when windows are open.
// Not a transition: it only runs while the wallpaper is idle.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 dims;      // x: width px, y: height px, z: time s, w: has mask (0/1)
    vec4 fxv;       // x: blur 0..1, y: dim 0..1, z: pulse 0..1, w: rim glow 0..1
    vec4 parts;     // x: kind (0 none, 1 snow, 2 rain, 3 dust), y: density, z: char blur share, w: clock on (0/1)
    vec4 glowCol;   // rim / pulse tint
} u;

layout(binding = 1) uniform sampler2D wall;
layout(binding = 2) uniform sampler2D field;
layout(binding = 3) uniform sampler2D clockTex;

float hash12(vec2 p) { vec3 p3 = fract(vec3(p.xyx) * 0.1031); p3 += dot(p3, p3.yzx + 33.33); return fract((p3.x + p3.y) * p3.z); }
vec2 hash22(vec2 p) { vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973)); p3 += dot(p3, p3.yzx + 33.33); return fract((p3.xx + p3.yz) * p3.zy); }

vec3 blurred(vec2 uv, float amt) {
    if (amt < 0.01) return texture(wall, uv).rgb;
    float lod = amt * 5.5;
    vec2 px = vec2(1.0) / u.dims.xy * exp2(lod) * 0.9;
    vec3 c = textureLod(wall, uv, lod).rgb * 0.4;
    c += textureLod(wall, uv + vec2( px.x,  px.y), lod).rgb * 0.15;
    c += textureLod(wall, uv + vec2(-px.x,  px.y), lod).rgb * 0.15;
    c += textureLod(wall, uv + vec2( px.x, -px.y), lod).rgb * 0.15;
    c += textureLod(wall, uv + vec2(-px.x, -px.y), lod).rgb * 0.15;
    return c;
}

// one layer of falling particles; returns alpha
float layer(vec2 p, float cell, float speed, float size, float drift, float t, float kind, float dens) {
    vec2 q = p / cell;
    q.y -= t * speed;
    q.x += sin(q.y * 0.35 + t * 0.4) * drift;
    vec2 id = floor(q);
    vec2 f = fract(q) - 0.5;
    float a = 0.0;
    if (hash12(id) > dens) return 0.0;
    vec2 o = (hash22(id) - 0.5) * 0.7;
    vec2 d = f - o;
    if (kind < 1.5) {                       // snow: soft round flakes
        a = smoothstep(size, size * 0.25, length(d));
    } else if (kind < 2.5) {                // rain: thin slanted streaks
        d.x += d.y * 0.18;
        a = smoothstep(size * 0.16, 0.0, abs(d.x)) * smoothstep(size * 2.6, 0.0, abs(d.y));
    } else {                                // dust: tiny twinkling motes
        float tw = 0.5 + 0.5 * sin(t * 1.7 + hash12(id + 7.0) * 30.0);
        a = smoothstep(size, 0.0, length(d)) * tw;
    }
    return a;
}

vec4 particles(vec2 px, float t) {
    float k = u.parts.x;
    if (k < 0.5) return vec4(0.0);
    float dens = u.parts.y;
    float a = 0.0;
    if (k < 1.5) {
        a += layer(px, 90.0, 0.55, 0.22, 0.6, t, k, dens) * 0.9;
        a += layer(px + 37.0, 55.0, 0.75, 0.18, 0.5, t, k, dens) * 0.6;
        a += layer(px + 91.0, 34.0, 1.0, 0.16, 0.4, t, k, dens) * 0.35;
        return vec4(vec3(1.0), clamp(a, 0.0, 1.0) * 0.85);
    } else if (k < 2.5) {
        a += layer(px, 70.0, 9.0, 0.5, 0.0, t, k, dens) * 0.55;
        a += layer(px + 51.0, 44.0, 12.0, 0.45, 0.0, t, k, dens) * 0.35;
        return vec4(vec3(0.75, 0.85, 1.0), clamp(a, 0.0, 1.0) * 0.6);
    }
    a += layer(px, 120.0, -0.08, 0.06, 1.2, t, k, dens * 0.5);
    a += layer(px + 63.0, 70.0, -0.05, 0.07, 1.6, t, k, dens * 0.5) * 0.7;
    return vec4(mix(vec3(1.0, 0.92, 0.75), u.glowCol.rgb, 0.4), clamp(a, 0.0, 1.0) * 0.9);
}

void main() {
    vec2 uv = qt_TexCoord0;
    vec2 px = uv * u.dims.xy;
    float t = u.dims.z;

    // character mask from the cut-out: B < 0.5 is inside
    float mask = 0.0, rim = 0.0;
    if (u.dims.w > 0.5) {
        float b = texture(field, uv).b;
        mask = 1.0 - smoothstep(0.44, 0.52, b);
        rim = pow(smoothstep(0.66, 0.5, b), 2.0) * (1.0 - mask);
    }

    float blur = u.fxv.x, dim = u.fxv.y, pulse = u.fxv.z;

    // background: blurred / dimmed, pulses with the bass
    vec3 bg = blurred(uv, blur) * (1.0 - dim * 0.45);
    bg *= 1.0 + pulse * 0.22;
    bg += u.glowCol.rgb * pulse * 0.06;

    // things that live behind the character
    vec4 pr = particles(px, t);
    bg = mix(bg, pr.rgb, pr.a);
    if (u.parts.w > 0.5) {
        vec4 c = texture(clockTex, uv);          // premultiplied
        bg = bg * (1.0 - c.a) + c.rgb;
    }
    bg += u.glowCol.rgb * rim * (u.fxv.w * 0.32 + pulse * 0.8);

    // the character stays (mostly) sharp in front
    vec3 ch = blurred(uv, blur * u.parts.z) * (1.0 - dim * 0.3);
    fragColor = vec4(mix(bg, ch, mask), 1.0) * u.qt_Opacity;
}
