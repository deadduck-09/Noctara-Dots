// Umbriel screen effect: raindrops with wake beads and condensation.
const float COLUMN_WIDTH_PX    = 92.0;
const float DROP_RADIUS_PX     = 14.5;
const float FALL_SPEED         = 1.15;
const float REFRACTION_PX      = 18.0;
const float WAKE_BEAD_STRENGTH = 0.55;
const float MICRO_MIST_DENSITY = 0.50;
const float SPECULAR_RIM       = 0.22;
const float LOOP_SECONDS       = 48.0;
const float EDGE_FADE_PX       = 48.0;
const float TAU = 6.283185307179586;

// Float-only hash: GLSL ES 1.00 has no unsigned or bitwise operations.
float hash12(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}

vec3 rainTrackLayer(vec2 pixel, float scale, float phase, float salt) {
    vec2 cellDim = vec2(COLUMN_WIDTH_PX * scale, COLUMN_WIDTH_PX * 3.2 * scale);
    float colIdx = floor(pixel.x / cellDim.x);

    float colSeed = hash12(vec2(colIdx + salt * 313.0, salt));
    float speedCycles = (1.0 + floor(colSeed * 2.0)) * FALL_SPEED;

    float rawT = phase * speedCycles + colSeed * TAU;
    float trickleY = (rawT + 0.28 * sin(rawT * 3.0)) / TAU * cellDim.y;

    vec2 gridPos = vec2(pixel.x, pixel.y - trickleY);
    vec2 cell = floor(gridPos / cellDim);
    vec2 local = (fract(gridPos / cellDim) - 0.5) * cellDim;

    float cellSeed = hash12(cell + vec2(0.0, salt * 97.0));

    float wiggle = sin(pixel.y / (55.0 * scale) + cellSeed * TAU) * (cellDim.x * 0.22);
    vec2 dropPos = vec2(wiggle, (cellSeed - 0.5) * cellDim.y * 0.25);

    vec2 delta = local - dropPos;
    vec2 shapedDelta = vec2(delta.x, delta.y * (delta.y < 0.0 ? 0.72 : 1.12));
    float dropR = DROP_RADIUS_PX * scale * mix(0.75, 1.15, cellSeed);
    float dist = length(shapedDelta);

    vec2 normal = vec2(0.0);
    float spec = 0.0;

    if (dist < dropR) {
        float normR = dist / dropR;
        float dome = 1.0 - smoothstep(0.0, 1.0, normR);
        normal = -(delta / max(dropR, 1.0)) * dome;
        float rim = smoothstep(0.55, 0.95, normR) * (1.0 - smoothstep(0.95, 1.0, normR));
        float lightAlign = clamp((-delta.x * 0.5 + delta.y * 0.85) / max(dist, 1.0), 0.0, 1.0);
        spec = rim * lightAlign;
    }

    if (delta.y < 0.0 && delta.y > -cellDim.y * 0.55) {
        float trailFade = 1.0 - smoothstep(0.0, cellDim.y * 0.55, -delta.y);
        float beadSpacing = 22.0 * scale;
        float beadY = (fract(pixel.y / beadSpacing) - 0.5) * beadSpacing;
        vec2 beadDelta = vec2(delta.x, beadY);
        float beadR = dropR * 0.36 * trailFade;
        float beadDist = length(beadDelta);
        if (beadDist < beadR && beadR > 1.0) {
            float beadDome = (1.0 - beadDist / beadR) * WAKE_BEAD_STRENGTH * trailFade;
            normal += -(beadDelta / beadR) * beadDome;
        }
    }

    return vec3(normal, spec);
}

vec4 screen(vec2 uv) {
    vec2 size = umbriel_size * umbriel_scale; // output size in buffer pixels
    vec2 halfTexel = 0.5 / size;
    vec2 pixel = uv * size;
    float phase = mod(umbriel_time, LOOP_SECONDS) * (TAU / LOOP_SECONDS);

    vec3 layerA = rainTrackLayer(pixel, 1.00, phase, 1.0);
    vec3 layerB = rainTrackLayer(pixel + vec2(43.0, 71.0), 0.72, phase, 2.0);

    vec2 normal = layerA.xy + layerB.xy * 0.75;
    float spec = layerA.z + layerB.z * 0.75;

    float mistCellPx = 34.0;
    float mistSeed = hash12(floor(pixel / mistCellPx));
    if (mistSeed < MICRO_MIST_DENSITY) {
        vec2 mistLocal = (fract(pixel / mistCellPx) - 0.5) * mistCellPx;
        vec2 mistCenter = (vec2(mistSeed, fract(mistSeed * 13.7)) - 0.5) * (mistCellPx * 0.45);
        vec2 mistDelta = mistLocal - mistCenter;
        float mistR = mix(2.5, 5.5, fract(mistSeed * 7.3));
        float mistDist = length(mistDelta);
        if (mistDist < mistR) {
            float mistDome = 1.0 - smoothstep(0.0, mistR, mistDist);
            normal += -(mistDelta / mistR) * (mistDome * 0.45);
            spec += smoothstep(0.6, 0.95, mistDist / mistR) * 0.25;
        }
    }

    vec2 edge = min(uv, 1.0 - uv) * size;
    float edgeMask = smoothstep(0.0, EDGE_FADE_PX, min(edge.x, edge.y));

    vec2 moved = clamp(uv + (normal * REFRACTION_PX * edgeMask) / size,
        halfTexel, 1.0 - halfTexel);
    vec4 color = umbriel_sample(moved);

    vec3 rgb = color.rgb + vec3(0.90, 0.96, 1.00) * (spec * SPECULAR_RIM * color.a * edgeMask);
    return vec4(clamp(rgb, vec3(0.0), vec3(color.a)), color.a);
}
