#version 440
// GLORY picker: the character of a wallpaper thumbnail, cut out with its field map
// (B < 0.5 inside the character), for the pop-out cards.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 rim;      // rgb: rim glow colour, a: strength
};
layout(binding = 1) uniform sampler2D src;
layout(binding = 2) uniform sampler2D field;
void main() {
    vec2 uv = qt_TexCoord0;
    float b = texture(field, uv).b;
    float a = 1.0 - smoothstep(0.46, 0.53, b);
    float edge = smoothstep(0.40, 0.49, b) * a;            // a thin band just inside the edge
    vec4 c = texture(src, uv);
    vec3 col = mix(c.rgb, rim.rgb, edge * rim.a);
    fragColor = vec4(col * a, a) * qt_Opacity;
}
