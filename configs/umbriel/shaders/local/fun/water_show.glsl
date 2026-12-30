// Umbriel screen effect: two moving ripple sources that interfere.
const float TAU = 6.283185307179586;
const float LOOP_SECONDS = 24.0;
const float WAVELENGTH_PX = 125.0;
const float AMPLITUDE_PX = 2.5; // Per source.
const float EDGE_FADE_PX = 64.0;

vec2 ripple(vec2 delta, float phase) {
    float radius = length(delta);
    float envelope = smoothstep(0.0, 24.0, radius) / (1.0 + radius / 650.0);
    return delta / max(radius, 1.0) * sin(TAU * radius / WAVELENGTH_PX - phase)
        * envelope * AMPLITUDE_PX;
}

vec4 screen(vec2 uv) {
    vec2 size = umbriel_size * umbriel_scale; // output size in buffer pixels
    vec2 halfTexel = 0.5 / size;
    float phase = mod(umbriel_time, LOOP_SECONDS) * (TAU / LOOP_SECONDS);
    vec2 first = vec2(0.32 + 0.10 * cos(phase), 0.42 + 0.15 * sin(phase));
    vec2 second = vec2(0.68 + 0.12 * sin(phase), 0.58 + 0.13 * cos(phase * 2.0));
    vec2 offset = ripple((uv - first) * size, phase * 9.0)
        + ripple((uv - second) * size, phase * 11.0 + 1.7);
    vec2 edge = min(uv, 1.0 - uv) * size;
    float edgeMask = smoothstep(0.0, EDGE_FADE_PX, min(edge.x, edge.y));
    vec2 moved = clamp(uv + offset * edgeMask / size, halfTexel, 1.0 - halfTexel);
    return umbriel_sample(moved);
}
