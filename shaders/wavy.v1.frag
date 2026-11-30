#version 440
// GLORY — wavy progress (ring or line). The filled part is a travelling sine wave,
// the rest a flat dim track (Android 13 media style; idea from ambxst's circular_wavy).
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 geo;     // x: width px, y: height px, z: mode (0 ring, 1 line), w: stroke px
    vec4 wave;    // x: progress 0..1, y: amplitude px, z: waves (ring: count, line: px per wave), w: phase
    vec4 fillCol;
    vec4 trackCol;
} u;

const float PI = 3.14159265;

void main() {
    vec2 p = qt_TexCoord0 * u.geo.xy;
    float sw = u.geo.w * 0.5;
    float frac = clamp(u.wave.x, 0.0, 1.0);
    float A = u.wave.y;
    vec4 col = vec4(0.0);

    if (u.geo.z < 0.5) {
        // ---- ring: angle 0 at the top, clockwise ----
        vec2 c = u.geo.xy * 0.5;
        vec2 d = p - c;
        float r = length(d);
        float ang = atan(d.x, -d.y);                // -PI..PI, 0 = up
        float t = (ang < 0.0 ? ang + 2.0 * PI : ang) / (2.0 * PI);   // 0..1 clockwise
        float R = min(c.x, c.y) - sw - A;
        float N = u.wave.z;
        float Rw = R + A * sin(N * t * 2.0 * PI - u.wave.w);
        float dR = A * N * cos(N * t * 2.0 * PI - u.wave.w);          // dRw/dtheta
        float dist = abs(r - Rw) / sqrt(1.0 + (dR * dR) / max(r * r, 1.0));
        float fill = 1.0 - smoothstep(sw - 0.6, sw + 0.6, dist);
        float trk = 1.0 - smoothstep(sw * 0.7 - 0.6, sw * 0.7 + 0.6, abs(r - R));
        float inFill = step(t, frac);
        col = inFill > 0.5 ? u.fillCol * fill : u.trackCol * trk;
    } else {
        // ---- line: left to right, centred vertically ----
        float W = u.geo.x;
        float cy = u.geo.y * 0.5;
        float xf = frac * W;
        float k = 2.0 * PI / max(u.wave.z, 1.0);
        // taper the wave at both ends of the filled part
        float env = smoothstep(0.0, 12.0, p.x) * smoothstep(0.0, 12.0, xf - p.x);
        float y = cy + A * env * sin(k * p.x - u.wave.w);
        float dy = A * env * k * cos(k * p.x - u.wave.w);
        float dist = abs(p.y - y) / sqrt(1.0 + dy * dy);
        float fill = (1.0 - smoothstep(sw - 0.6, sw + 0.6, dist)) * (1.0 - smoothstep(xf - 0.5, xf + 0.5, p.x));
        float trk = (1.0 - smoothstep(sw * 0.7 - 0.6, sw * 0.7 + 0.6, abs(p.y - cy))) * smoothstep(xf + sw * 2.0, xf + sw * 2.0 + 1.0, p.x);
        // round knob at the playhead
        float knob = 1.0 - smoothstep(sw * 1.9 - 0.6, sw * 1.9 + 0.6, length(p - vec2(xf, cy)));
        col = u.fillCol * max(fill, knob) + u.trackCol * trk * (1.0 - max(fill, knob));
    }
    fragColor = col * u.qt_Opacity;
}
