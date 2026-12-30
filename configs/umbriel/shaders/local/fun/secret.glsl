// Readable through a red filter; green and blue are random noise.
// Camouflage only, not real security.
vec4 screen(vec2 uv) {
    vec4 c = umbriel_sample(uv);
    float luma = dot(c.rgb, vec3(0.2126, 0.7152, 0.0722));
    vec2 cell = floor(uv * umbriel_size / 3.0);
    float a = fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
    float b = fract(sin(dot(cell, vec2(39.3468, 11.135))) * 24634.6345);
    return vec4(0.2 + 0.6 * luma, a, b, 1.0);
}
