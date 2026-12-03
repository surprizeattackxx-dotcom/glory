#version 440
// GLORY — Holographic HUD overlay: faint micro-scanlines, traveling sweep bar, and corner energy glow.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 colPrimary;
    vec4 colSecondary;
    vec4 geom; // x=width, y=height, z=time, w=intensity
} u;

void main() {
    vec2 uv = qt_TexCoord0;
    vec2 px = uv * max(u.geom.xy, vec2(1.0));
    float t = u.geom.z;
    float intensity = u.geom.w;

    // Subtle CRT/HUD horizontal micro-scanlines
    float scan = 0.5 + 0.5 * sin(px.y * 1.65);
    float scanAlpha = scan * 0.028 * intensity;

    // Traveling holographic sweep band
    float sweepPos = fract(t * 0.16) * 1.4 - 0.2;
    float sweep = exp(-pow((uv.y - sweepPos) * 7.5, 2.0));
    vec3 sweepCol = mix(u.colPrimary.rgb, u.colSecondary.rgb, uv.x);

    // Faint inner edge aura
    vec2 d = min(uv, 1.0 - uv) * u.geom.xy;
    float minEdge = min(d.x, d.y);
    float edgeGlow = exp(-minEdge * 0.09) * 0.12 * intensity;

    vec3 col = u.colPrimary.rgb * (scanAlpha + edgeGlow) + sweepCol * sweep * 0.09 * intensity;
    float alpha = (scanAlpha + edgeGlow + sweep * 0.09 * intensity);
    fragColor = vec4(col, alpha) * u.qt_Opacity;
}
