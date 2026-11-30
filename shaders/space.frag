#version 440
// GLORY — the Viewport. One procedural scene shared by every monitor: each output
// samples the same world (layout pixel coordinates), so the sky is continuous across screens.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 colA;    // deep space
    vec4 colB;    // nebula one
    vec4 colC;    // nebula two
    vec4 colD;    // atmosphere / starlight tint
    vec4 geo;     // xy: output origin in layout px, zw: output size px
    vec4 misc;    // x: time (s), y: dim (0..1), z: planet on (0/1), w: star density
    vec4 planet;  // xy: centre in layout px, z: radius px, w: spin (rad)
    vec4 sun;     // xyz: light direction
    vec4 audio;   // x: bass avg, yzw: band levels (drives a faint nebula breath)
} u;

float hash11(float p) { p = fract(p * 0.1031); p *= p + 33.33; p *= p + p; return fract(p); }
float hash21(vec2 p) { vec3 p3 = fract(vec3(p.xyx) * 0.1031); p3 += dot(p3, p3.yzx + 33.33); return fract((p3.x + p3.y) * p3.z); }
vec2 hash22(vec2 p) { vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973)); p3 += dot(p3, p3.yzx + 33.33); return fract((p3.xx + p3.yz) * p3.zy); }
float hash31(vec3 p3) { p3 = fract(p3 * 0.1031); p3 += dot(p3, p3.zyx + 31.32); return fract((p3.x + p3.y) * p3.z); }

float noise2(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash21(i), hash21(i + vec2(1, 0)), f.x),
               mix(hash21(i + vec2(0, 1)), hash21(i + vec2(1, 1)), f.x), f.y);
}
float noise3(vec3 p) {
    vec3 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(mix(hash31(i), hash31(i + vec3(1, 0, 0)), f.x),
                   mix(hash31(i + vec3(0, 1, 0)), hash31(i + vec3(1, 1, 0)), f.x), f.y),
               mix(mix(hash31(i + vec3(0, 0, 1)), hash31(i + vec3(1, 0, 1)), f.x),
                   mix(hash31(i + vec3(0, 1, 1)), hash31(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
float fbm2(vec2 p) {
    float a = 0.5, s = 0.0;
    for (int i = 0; i < 5; i++) { s += a * noise2(p); p = p * 2.03 + 11.7; a *= 0.5; }
    return s;
}
float fbm3(vec3 p) {
    float a = 0.5, s = 0.0;
    for (int i = 0; i < 5; i++) { s += a * noise3(p); p = p * 2.07 + 5.3; a *= 0.5; }
    return s;
}

// one layer of stars: cells, one star per cell, soft round point with a faint cross flare on the bright ones
vec3 stars(vec2 q, float scale, float seed, float t, float density) {
    vec2 g = q * scale;
    vec2 id = floor(g), f = fract(g);
    vec2 h = hash22(id + seed);
    float present = step(1.0 - density, hash21(id * 1.37 + seed));
    vec2 pos = 0.2 + 0.6 * h;
    vec2 d = f - pos;
    float r = length(d);
    float mag = pow(hash21(id + seed * 3.1), 6.0);
    float size = 0.012 + 0.05 * mag;
    float core = smoothstep(size, 0.0, r);
    float flare = mag * 0.6 * (smoothstep(0.22, 0.0, abs(d.x)) * smoothstep(0.012, 0.0, abs(d.y))
                              + smoothstep(0.22, 0.0, abs(d.y)) * smoothstep(0.012, 0.0, abs(d.x)));
    float tw = 0.75 + 0.25 * sin(t * (0.8 + 2.4 * h.x) + h.y * 6.283);
    float temp = hash21(id + 91.7 + seed);
    vec3 tint = mix(vec3(0.75, 0.85, 1.0), vec3(1.0, 0.88, 0.7), temp);
    return tint * (core + flare) * tw * present * (0.35 + 1.4 * mag);
}

vec3 planetColor(vec3 n, vec3 L, float t, out float alpha) {
    // rotate the surface about Y
    float c = cos(u.planet.w), s = sin(u.planet.w);
    vec3 sn = vec3(c * n.x + s * n.z, n.y, -s * n.x + c * n.z);

    float h = fbm3(sn * 2.4 + 3.1);
    float ridge = fbm3(sn * 6.0 + 9.0);
    float sea = 0.50;
    vec3 ocean = mix(vec3(0.015, 0.05, 0.14), vec3(0.04, 0.19, 0.42) + u.colB.rgb * 0.18, smoothstep(0.2, 0.5, h));
    vec3 land = mix(vec3(0.14, 0.22, 0.10) + u.colC.rgb * 0.15, vec3(0.74, 0.66, 0.52), smoothstep(0.5, 0.85, h + 0.15 * ridge));
    float shore = smoothstep(sea - 0.01, sea + 0.015, h);
    vec3 albedo = mix(ocean, land, shore);
    // polar caps
    float cap = smoothstep(0.78, 0.92, abs(sn.y) + 0.12 * (h - 0.5));
    albedo = mix(albedo, vec3(0.92, 0.95, 1.0), cap);
    // clouds, drifting slightly faster than the ground
    float cl = fbm3(vec3(sn.x * c - sn.z * s, sn.y, sn.z * c + sn.x * s) * 3.2 + vec3(t * 0.004, 0.0, 17.0));
    float clouds = smoothstep(0.52, 0.78, cl);

    float ndl = dot(n, L);
    float day = smoothstep(-0.08, 0.28, ndl);
    float diffuse = clamp(ndl, 0.0, 1.0);
    vec3 lit = albedo * (0.05 + diffuse * 1.15);
    lit = mix(lit, vec3(1.0) * (0.06 + diffuse * 1.1), clouds * 0.85);
    // sea glint
    float spec = pow(clamp(dot(reflect(-L, n), vec3(0, 0, 1)), 0.0, 1.0), 40.0) * (1.0 - shore) * (1.0 - clouds);
    lit += u.colD.rgb * spec * 0.8;
    // city lights on the night side
    float cities = smoothstep(0.66, 0.78, fbm3(sn * 14.0 + 40.0)) * shore * (1.0 - cap) * (1.0 - clouds);
    lit += vec3(1.0, 0.75, 0.42) * cities * (1.0 - day) * 0.9;
    // twilight band: warm along the terminator
    float tw = exp(-pow((ndl - 0.02) * 6.0, 2.0));
    lit += u.colD.rgb * 0.25 * tw;
    alpha = 1.0;
    return lit;
}

void main() {
    vec2 px = u.geo.xy + qt_TexCoord0 * u.geo.zw;
    float U = 2160.0;
    vec2 q = (px - vec2(3840.0, 2160.0)) / U;
    float t = u.misc.x;

    // ---- space ground
    float vgrad = smoothstep(-1.4, 1.4, q.y);
    vec3 col = u.colA.rgb * mix(0.55, 1.35, vgrad);

    // ---- nebula (domain-warped fbm, drifts very slowly)
    vec2 w = q * 1.15 + vec2(t * 0.0025, -t * 0.0015);
    float warp = fbm2(w * 2.1 + t * 0.004);
    float n1 = fbm2(w * 1.5 + warp * 1.6);
    float n2 = fbm2(w * 2.4 - 4.0 + warp * 1.2 - t * 0.003);
    col += u.colB.rgb * pow(smoothstep(0.34, 0.92, n1), 1.7) * 0.75;
    col += u.colC.rgb * pow(smoothstep(0.38, 1.0, n2), 2.0) * 0.55;
    // a bright galactic band running corner to corner
    float band = exp(-pow((q.y * 0.7 + q.x * 0.55 + 0.1) * 2.2, 2.0));
    col += mix(u.colB.rgb, u.colD.rgb, 0.4) * band * smoothstep(0.3, 0.9, fbm2(w * 3.0 + 7.0)) * 0.5;

    // ---- music: the nebula breathes with the bass (subtle; zero when silent)
    float beat = clamp(u.audio.x, 0.0, 1.0);
    float lit = pow(smoothstep(0.30, 0.95, n1), 1.5);
    col += u.colB.rgb * lit * beat * 0.10;

    // ---- stars, three depth layers with parallax drift
    float dens = u.misc.w;
    col += stars(q + vec2(t * 0.0004, 0.0), 38.0, 1.0, t, dens * 0.22);
    col += stars(q + vec2(t * 0.0009, 0.0), 22.0, 2.0, t, dens * 0.16);
    col += stars(q + vec2(t * 0.0018, 0.0), 11.0, 3.0, t, dens * 0.10) * 1.25;

    // ---- the planet and its moon
    if (u.misc.z > 0.5) {
        vec2 pc = u.planet.xy;
        float R = u.planet.z;
        vec3 L = normalize(u.sun.xyz);
        vec2 d = (px - pc) / R;
        float r = length(d);

        // atmosphere glow outside the limb, strongest on the lit side
        if (r > 1.0 && r < 1.7) {
            vec2 dn = d / r;
            float lit = clamp(dot(vec3(dn, 0.35), L) * 0.8 + 0.5, 0.0, 1.0);
            float glow = exp(-(r - 1.0) * 9.0) * lit;
            col += u.colD.rgb * glow * 0.85 + u.colB.rgb * exp(-(r - 1.0) * 3.0) * lit * 0.22;
        }
        if (r < 1.0) {
            float z = sqrt(1.0 - r * r);
            vec3 n = vec3(d.x, -d.y, z);
            float a;
            vec3 pcol = planetColor(n, L, t, a);
            // atmospheric rim
            float rim = pow(1.0 - z, 2.6);
            float rimLit = clamp(dot(n, L) * 0.9 + 0.35, 0.0, 1.0);
            pcol += u.colD.rgb * rim * rimLit * 1.1;
            // soft limb
            col = mix(col, pcol, smoothstep(1.0, 0.994, r));
        }

        // moon
        float ma = t * 0.012 + 0.9;
        vec2 mc = pc + vec2(cos(ma) * R * 2.05, -0.95 * R - sin(ma) * R * 0.15);
        float MR = R * 0.17;
        vec2 md = (px - mc) / MR;
        float mr = length(md);
        if (mr < 1.0) {
            float mz = sqrt(1.0 - mr * mr);
            vec3 mn = vec3(md.x, -md.y, mz);
            float surf = fbm3(mn * 5.0 + 2.0);
            float crater = smoothstep(0.55, 0.62, fbm3(mn * 11.0));
            vec3 mcol = vec3(0.72, 0.7, 0.68) * (0.55 + 0.7 * surf) * (1.0 - 0.25 * crater);
            col = mix(col, mcol * (0.04 + 1.1 * clamp(dot(mn, L), 0.0, 1.0)), smoothstep(1.0, 0.985, mr));
        }
    }

    // ---- finish: vignette, dim for the work monitors, dither
    float vg = 1.0 - 0.28 * dot(q * vec2(0.55, 0.8), q * vec2(0.55, 0.8));
    col *= vg;
    col = 1.0 - exp(-col * 1.25);            // soft filmic shoulder
    col = pow(col, vec3(0.92));
    float dim = u.misc.y;
    col = mix(col, col * u.colA.rgb * 2.2 + col * 0.18, dim * 0.65);
    col *= mix(1.0, 0.62, dim);
    col += (hash21(px + fract(t)) - 0.5) / 255.0;
    fragColor = vec4(col, 1.0) * u.qt_Opacity;
}
