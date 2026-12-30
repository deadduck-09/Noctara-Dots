// Umbriel screen effect: character rain over your normal.
const float DOT_PX = 2.0;      // size of one glyph pixel: 1.0 = finer, 3.0 = chunkier

// Five rows of a 5x5 glyph, returned one row (0..31) at a time.
float pickRow(float row, float a, float b, float c, float d, float e) {
    if (row < 0.5) return a;
    if (row < 1.5) return b;
    if (row < 2.5) return c;
    if (row < 3.5) return d;
    return e;
}

// Characters from empty to dense:  space . : - = + * # % @
float glyphRow(float level, float row) {
    if (level < 0.5) return 0.0;
    if (level < 1.5) return pickRow(row,  0.0,  0.0,  0.0,  0.0,  4.0);
    if (level < 2.5) return pickRow(row,  0.0,  4.0,  0.0,  4.0,  0.0);
    if (level < 3.5) return pickRow(row,  0.0,  0.0, 14.0,  0.0,  0.0);
    if (level < 4.5) return pickRow(row,  0.0, 14.0,  0.0, 14.0,  0.0);
    if (level < 5.5) return pickRow(row,  4.0,  4.0, 31.0,  4.0,  4.0);
    if (level < 6.5) return pickRow(row, 21.0, 14.0, 31.0, 14.0, 21.0);
    if (level < 7.5) return pickRow(row, 10.0, 31.0, 10.0, 31.0, 10.0);
    if (level < 8.5) return pickRow(row, 25.0, 26.0,  4.0, 11.0, 19.0);
    return pickRow(row, 14.0, 17.0, 23.0, 16.0, 14.0);
}

const float SPEED = 14.0;      // rows per second
const float TAIL = 18.0;       // trail length in characters
const float OPACITY = 0.7;     // strength of the rain over your screen
const float DENSITY = 0.6;     // share of columns that have rain
const vec3 RAIN = vec3(0.2, 1.0, 0.4);

float hash(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}

vec4 screen(vec2 uv) {
    vec4 color = umbriel_sample(uv);   // your screen, untouched
    vec2 size = umbriel_size * umbriel_scale;
    float cellPx = 6.0 * DOT_PX;
    vec2 pixel = uv * size;
    vec2 cell = floor(pixel / cellPx);

    if (hash(vec2(cell.x, 31.0)) > DENSITY) return color;

    float t = mod(umbriel_time, 600.0);
    float seed = hash(vec2(cell.x, 7.0));
    float period = size.y / cellPx + TAIL;
    float head = mod(t * SPEED * (0.5 + seed) + seed * 997.0, period);
    float behindHead = head - cell.y;
    if (behindHead < 0.0 || behindHead >= TAIL) return color;

    vec2 dotPos = floor((pixel - cell * cellPx) / DOT_PX);
    if (dotPos.x >= 5.0 || dotPos.y >= 5.0) return color;

    float tick = mod(floor(t * 6.0 + hash(cell) * 6.0), 97.0);
    float level = 1.0 + floor(hash(cell + vec2(tick, tick * 3.0)) * 8.999);
    float bits = glyphRow(level, dotPos.y);
    float divisor = floor(pow(2.0, 4.0 - dotPos.x) + 0.5);
    if (mod(floor((bits + 0.5) / divisor), 2.0) < 0.5) return color;

    float trail = 1.0 - behindHead / TAIL;
    vec3 rain = behindHead < 1.0 ? vec3(0.85, 1.0, 0.9) : RAIN;
    // The tail turns transparent instead of dark.
    return vec4(mix(color.rgb, rain * color.a, trail * OPACITY), color.a);
}
