// Changing TV channels: static and tearing peak halfway through the switch.
vec4 animation(vec2 uv) {
    float p = clamp(umbriel_clamped_progress, 0.0, 1.0);
    float k = 4.0 * p * (1.0 - p);

    float band = floor(uv.y * 60.0);
    float n = fract(sin(band * 12.9898 + floor(p * 18.0) * 78.233) * 43758.5453);
    vec2 q = vec2(uv.x + (n - 0.5) * 0.06 * k, uv.y);

    vec4 c = p < 0.5 ? umbriel_sample(q) : umbriel_sample_incoming(q);

    float grain = fract(sin(dot(floor(uv * 400.0) + p * 37.0, vec2(12.9898, 78.233))) * 43758.5453);
    c.rgb = mix(c.rgb, vec3(grain) * c.a, 0.5 * k * k);
    c.rgb *= 1.0 - 0.3 * k * (0.5 + 0.5 * sin(uv.y * 600.0));
    return c;
}
