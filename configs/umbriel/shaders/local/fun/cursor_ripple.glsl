// Umbriel cursor effect: ripples around the pointer that settle after it stops.
const float RADIUS_PX      = 340.0; // keep equal to radius in effect.toml
const float INNER_CALM_PX  = 12.0;
const float WAVELENGTH_PX  = 72.0;
const float AMPLITUDE_PX   = 5.0;
const float WAVE_SPEED_HZ  = 0.5;
const float SETTLE_SECONDS = 2.0;   // motion history lasts 2 s at most
const float TAU = 6.283185307179586;

vec4 cursor(vec2 uv) {
    int count = int(umbriel_pointer_count);

    // Age of the newest sample = time since the pointer last moved.
    float idle = SETTLE_SECONDS;
    for (int i = 0; i < 64; i++) {
        if (i == count - 1) idle = umbriel_pointer_path[i].z;
    }
    if (idle >= SETTLE_SECONDS) return umbriel_sample(uv);

    vec2 delta = (uv - umbriel_pointer) * umbriel_size;
    float radius = length(delta);
    if (radius >= RADIUS_PX) return umbriel_sample(uv);

    float activity = 1.0 - smoothstep(0.0, SETTLE_SECONDS, idle);
    float envelope = 1.0 - smoothstep(0.0, RADIUS_PX, radius);
    float centerMask = smoothstep(0.0, INNER_CALM_PX, radius);

    float phase = TAU * (radius / WAVELENGTH_PX - mod(umbriel_time, 8.0) * WAVE_SPEED_HZ);
    vec2 offset = (delta / max(radius, 1.0)) * sin(phase) * AMPLITUDE_PX
        * envelope * centerMask * activity;

    return umbriel_sample(clamp(uv + offset / umbriel_size, 0.0, 1.0));
}
