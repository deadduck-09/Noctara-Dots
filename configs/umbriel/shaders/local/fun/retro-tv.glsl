vec4 screen(vec2 uv) {
    vec2 c = uv - 0.5;
    vec2 q = 0.5 + c * (1.0 + 0.12 * dot(c, c));
    if (q.x < 0.0 || q.x > 1.0 || q.y < 0.0 || q.y > 1.0)
        return vec4(0.0, 0.0, 0.0, 1.0);

    vec2 s = vec2(1.5 / umbriel_size.x, 0.0);
    vec3 col = vec3(umbriel_sample(q + s).r, umbriel_sample(q).g, umbriel_sample(q - s).b);

    col *= 0.85 + 0.15 * sin(q.y * umbriel_size.y * 2.0);
    float roll = fract(q.y - umbriel_time * 0.12);
    col *= 1.0 + 0.08 * smoothstep(0.85, 1.0, roll);
    float n = fract(sin(dot(q + fract(umbriel_time), vec2(12.9898, 78.233))) * 43758.5453);
    col += (n - 0.5) * 0.06;
    col *= 1.0 - 0.9 * dot(c, c);
    return vec4(col * 1.1, 1.0);
}
