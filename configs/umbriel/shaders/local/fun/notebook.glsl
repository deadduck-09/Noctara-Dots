// Ruled notebook paper over the whole screen.
const float DARK_UI = 1.0;   // 1.0 flips dark themes to ink on paper; 0.0 keeps colours

vec4 screen(vec2 uv) {
    vec4 src = umbriel_sample(uv);
    vec3 c = src.rgb;
    float hi = max(c.r, max(c.g, c.b));
    float lo = min(c.r, min(c.g, c.b));
    c = mix(c, c + vec4(1.0 - hi - lo), DARK_UI);

    vec2 px = uv * umbriel_size;
    vec3 paper = vec3(0.97, 0.95, 0.88);
    float rule = 1.0 - step(1.0, mod(px.y, 28.0));
    float margin = 1.0 - step(1.5, abs(px.x - 56.0));
    paper = mix(paper, vec3(0.55, 0.70, 0.90), 0.7 * rule);
    paper = mix(paper, vec3(0.90, 0.40, 0.40), 0.8 * margin);
    float grain = fract(sin(dot(floor(px), vec2(12.9898, 78.233))) * 43758.5453);
    paper += (grain - 0.5) * 0.05;
    vec3 col = c * paper;

    // punched holes down the left edge
    float spacing = umbriel_size.y / 4.0;
    vec2 hole = vec2(px.x - 24.0, mod(px.y, spacing) - spacing * 0.5);
    col = mix(col, vec3(0.12), 1.0 - smoothstep(8.0, 9.5, length(hole)));
    return vec4(col, src.a);
}
