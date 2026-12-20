#version 440
// Sand dissolve: the old wallpaper erodes grain by grain, left to right along
// `wind`, and the grains blow away with the wind, fall a little and thin out.
// Output is premultiplied and transparent where nothing is left, so whatever is
// underneath (the new wallpaper) shows through.
//
// No state: every pixel works out from `progress` alone which grains are still
// attached and which blown grains land on it, by looking *back* along the wind.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float progress;   // 0..1 over the whole effect
    vec2 size;        // item size in px
    float grain;      // grain edge length in px
    vec2 wind;        // unit vector the sand travels along
};
layout(binding = 1) uniform sampler2D source;

const int SAMPLES = 12;     // blown grains that can land on one pixel
const float LIFE = 0.5;     // how long a grain flies, in units of the sweep
const float REACH = 0.30;   // farthest flight, as a fraction of the screen
const float SPREAD = 0.10;  // sideways scatter
const float FALL = 0.22;    // how far grains sink, as a fraction of the height
const float DENSITY = 0.45; // share of candidate grains actually drawn

float hash(vec2 v) {
    return fract(sin(dot(v, vec2(12.9898, 78.233))) * 43758.5453);
}

// When a grain lets go, 0..1: a front sweeping along `wind`, wavy and ragged.
float releaseTime(vec2 cell) {
    vec2 c = (cell + 0.5) * grain;
    float extent = abs(wind.x) * size.x + abs(wind.y) * size.y;
    float s = dot(c - 0.5 * size, wind) / extent + 0.5;
    s += 0.05 * sin(6.0 * c.y / size.y) + 0.03 * sin(17.0 * c.y / size.y + 1.3);
    return clamp(0.78 * s + 0.22 * hash(cell), 0.0, 1.0);
}

void main() {
    vec2 uv = qt_TexCoord0;
    vec2 p = uv * size;
    float u = progress * (1.0 + LIFE);
    float extent = abs(wind.x) * size.x + abs(wind.y) * size.y;
    vec2 perp = vec2(-wind.y, wind.x);
    vec2 cell = floor(p / grain);

    // Grains that have not let go yet.
    vec4 base = vec4(0.0);
    if (u < releaseTime(cell))
        base = texture(source, uv);

    // Grains in flight.
    vec4 dust = vec4(0.0);
    for (int i = 0; i < SAMPLES; i++) {
        float fi = float(i);
        float r1 = hash(cell + vec2(fi * 7.13, fi * 3.71 + 1.0));
        float r2 = hash(cell.yx + vec2(fi * 5.37 + 2.0, fi * 9.11));
        float r3 = hash(cell + vec2(fi * 2.17 + 4.0, fi * 6.43 + 3.0));
        float r4 = hash(cell + vec2(fi * 4.91 + 6.0, fi * 8.29 + 5.0));
        float r5 = hash(vec2(cell.x * 1.7 + fi * 1.3, cell.y * 2.3 + fi));

        float dist = REACH * extent * u * (0.03 + pow(r1, 1.6));
        float side = (r3 - 0.5) * SPREAD * extent * u;
        vec2 offset = wind * dist + perp * side + vec2(0.0, FALL * size.y * r2 * u * u);

        vec2 s = p - offset;                       // where this grain came from
        if (s.x < 0.0 || s.y < 0.0 || s.x >= size.x || s.y >= size.y)
            continue;
        vec2 sc = floor(s / grain);
        float tau = u - releaseTime(sc);           // time since it let go
        if (tau < 0.0 || tau > LIFE)
            continue;
        float t01 = clamp(tau / LIFE, 0.0, 1.0);
        if (r4 >= DENSITY || r5 <= pow(t01, 1.1))  // thin out as it ages
            continue;

        vec4 c = texture(source, (sc + 0.5) * grain / size);
        dust = dust + (1.0 - dust.a) * vec4(c.rgb * c.a, c.a);
    }

    fragColor = (dust + base * (1.0 - dust.a)) * qt_Opacity;
}
