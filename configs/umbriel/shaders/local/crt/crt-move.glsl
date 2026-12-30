// Old TV signal wobble while a window moves; fades out at both ends.
vec4 animation(vec2 uv) {
    float p = clamp(umbriel_linear_progress, 0.0, 1.0);
    float k = 4.0 * p * (1.0 - p);
    if (k < 0.001) return umbriel_sample(uv);

    float band = floor(uv.y * 90.0);
    float n = fract(sin(band * 12.9898 + floor(p * 14.0) * 78.233) * 43758.5453);
    float x = uv.x + (n - 0.5) * 0.02 * k;
    vec2 s = vec2(0.006 * k, 0.0);

    vec4 c = umbriel_sample(vec2(x, uv.y));
    c.r = umbriel_sample(vec2(x, uv.y) + s).r;
    c.b = umbriel_sample(vec2(x, uv.y) - s).b;

    float line = 0.5 + 0.5 * sin(uv.y * 600.0);
    float roll = smoothstep(0.12, 0.0, abs(uv.y - fract(p * 1.5)));
    c.rgb *= 1.0 - 0.3 * k * line;
    c.rgb += 0.15 * k * roll * c.a;
    c.rgb = min(c.rgb, vec3(c.a));
    return c;
}
