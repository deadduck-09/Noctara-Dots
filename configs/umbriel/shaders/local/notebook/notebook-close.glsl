// Overview: the page folds shut toward the left spine, then opens again.
vec4 animation(vec2 uv) {
    float p = clamp(umbriel_clamped_progress, 0.0, 1.0);
    float k = 4.0 * p * (1.0 - p);
    if (k < 0.001) return umbriel_sample(uv);

    float width = 1.0 - 0.85 * k;
    float x = uv.x / width;
    if (x > 1.0) {
        float a = 0.6 * k * (1.0 - smoothstep(0.0, 0.1, uv.x - width));
        return vec4(0.0, 0.0, 0.0, a);
    }
    // the free edge lifts as the page closes
    float y = (uv.y - 0.5) * (1.0 + 0.18 * k * x) + 0.5;
    if (y < 0.0 || y > 1.0) return vec4(0.0);
    vec4 c = umbriel_sample(vec2(x, y));
    c.rgb *= 1.0 - 0.45 * k * x;
    return c;
}
