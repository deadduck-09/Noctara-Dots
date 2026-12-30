vec4 screen(vec2 uv) {
    float px = 5.0 + 4.0 * abs(uv.x - 0.5);
    vec2 s = vec2(px / umbriel_size.x, 0.0);
    vec4 left = umbriel_sample(uv + s);
    vec4 right = umbriel_sample(uv - s);
    return vec4(left.r, right.g, right.b, umbriel_sample(uv).a);
}
