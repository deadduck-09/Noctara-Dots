// Workspace switch: the old page turns over to show the next one.
vec4 animation(vec2 uv) {
    float p = clamp(umbriel_clamped_progress, 0.0, 1.0);
    float fold = 1.0 - p;
    float flap = 0.18 * sin(p * 3.14159265);
    if (uv.x > fold) {
        vec4 next = umbriel_sample_incoming(uv);
        float shadow = 1.0 - smoothstep(0.0, 0.08, uv.x - fold);
        next.rgb *= 1.0 - 0.45 * shadow * sin(p * 3.14159265);
        return next;
    }
    if (flap > 0.001 && uv.x > fold - flap) {
        float t = (uv.x - (fold - flap)) / flap;
        vec3 paper = vec3(0.95, 0.93, 0.86) * (0.72 + 0.28 * sin(t * 3.14159265));
        return vec4(paper, 1.0);
    }
    return umbriel_sample(uv);
}
