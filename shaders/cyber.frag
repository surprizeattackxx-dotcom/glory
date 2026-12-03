#version 440
// GLORY — Cyber Rain procedural world. Diagonal neon rain streaks + city horizon glow, audio-reactive.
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

float rainLayer(vec2 world, float scale, float speed, float t) {
    vec2 p = world / scale;
    p.x += p.y * 0.18;
    float colId = floor(p.x);
    float offset = hash21(vec2(colId, scale)) * 20.0;
    float spd = speed * (0.75 + 0.5 * hash21(vec2(colId, 7.1)));
    float y = p.y - t * spd - offset;
    float cell = floor(y);
    float fy = fract(y);
    float fx = abs(fract(p.x) - 0.5);
    float onDrop = step(0.48, hash21(vec2(colId, cell)));
    float streak = smoothstep(0.08, 0.0, fx) * smoothstep(0.0, 0.2, fy) * smoothstep(1.0, 0.35, fy);
    return streak * onDrop;
}

void main() {
    vec2 uv = qt_TexCoord0;
    vec2 world = u.geo.xy + uv * u.geo.zw;
    float t = u.misc.x;
    float beat = clamp(u.audio.x, 0.0, 1.0);

    // Night gradient + low neon city fog
    vec3 col = mix(u.colA.rgb * 0.45, u.colB.rgb * 0.28, pow(uv.y, 1.8));
    float mist = exp(-pow((uv.y - 0.88) * 5.0, 2.0));
    col += mix(u.colC.rgb, u.colD.rgb, 0.5) * mist * (0.28 + 0.35 * beat);

    // Three parallax rain layers
    float r1 = rainLayer(world, 34.0, 4.2, t);
    float r2 = rainLayer(world + vec2(170.0, 90.0), 52.0, 6.0, t);
    float r3 = rainLayer(world + vec2(410.0, 230.0), 82.0, 8.2, t);

    col += u.colD.rgb * r1 * (0.35 + 0.35 * beat);
    col += u.colC.rgb * r2 * 0.55;
    col += mix(u.colD.rgb, vec3(1.0), 0.35) * r3 * 0.75;

    // Subtle scanline + dim
    float scan = 0.96 + 0.04 * sin(world.y * 1.5);
    col *= scan * (1.0 - u.misc.y * 0.42);
    fragColor = vec4(col, 1.0) * u.qt_Opacity;
}
