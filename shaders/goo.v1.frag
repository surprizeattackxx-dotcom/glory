#version 440
// GLORY — gooey bridges between the three pill islands. Draws the smooth union
// (polynomial smin) of three rounded boxes in the pill colour; with k = 0 it is just
// the islands, as k grows liquid necks stretch between them. Idea: caelestia Blobs.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 a;        // xywh of left island (item px)
    vec4 b;        // centre
    vec4 c;        // right
    vec4 radii;    // x: left r, y: centre r, z: right r, w: k (goo amount, px)
    vec4 size;     // xy: item size px, z: show left (0/1), w: show right (0/1)
    vec4 col;      // fill colour
} u;

float box(vec2 p, vec4 r, float rad) {
    vec2 c = r.xy + r.zw * 0.5;
    vec2 q = abs(p - c) - r.zw * 0.5 + rad;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - rad;
}
float smin(float x, float y, float k) {
    if (k <= 0.001) return min(x, y);
    float h = clamp(0.5 + 0.5 * (y - x) / k, 0.0, 1.0);
    return mix(y, x, h) - k * h * (1.0 - h);
}

void main() {
    vec2 p = qt_TexCoord0 * u.size.xy;
    float k = u.radii.w;
    float d = box(p, u.b, u.radii.y);
    if (u.size.z > 0.5) d = smin(d, box(p, u.a, u.radii.x), k);
    if (u.size.w > 0.5) d = smin(d, box(p, u.c, u.radii.z), k);
    float alpha = 1.0 - smoothstep(-0.75, 0.75, d);
    fragColor = vec4(u.col.rgb, 1.0) * u.col.a * alpha * u.qt_Opacity;
}
