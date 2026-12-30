// SPDX-License-Identifier: MIT
// Copyright (c) 2026 SKAND9337
// Camera-style motion blur: fading copies of a pointer along its last few milliseconds.
// Copy spacing, fade and opacity follow Pointer Afterimage Motion Blur by
// sidlikesgrapess (Unlicense). The pointer is drawn here, since shaders cannot read it.

const int POINTER_SHAPE = 0;      // 0 = standard arrow, 1 = hollow triangle (Marathon style).
const float POINTER_SIZE = 24.0;  // Match [input.cursor] size, in logical pixels.
const float OPACITY = 0.50;       // 0..1, strength right behind the pointer.
const float TRAIL = 0.0565;       // Seconds of movement covered by the blur; 0.010..0.150.
const float MIN_SPEED = 1100.0;   // Logical pixels per second; slower movement draws no blur. 0 = always.

const float COVER = 10.0 / 32.0;  // Travel covered by one copy, as a fraction of POINTER_SIZE.
const float MAX_JUMP = 900.0;     // Longer gaps between samples are treated as pointer warps.
const int COPIES = 24;            // Per path segment.

// Coverage left of the edge a -> b, averaged over one step of movement so copies merge
// smoothly. All shape coordinates are for a 32-pixel pointer with its hotspot at 0,0.
float edgeCover(vec2 p, vec2 a, vec2 b, float inset, vec2 stride, float pixel) {
    vec2 along = normalize(b - a);
    vec2 inward = vec2(along.y, -along.x);
    float soft = pixel + abs(dot(inward, stride));
    return clamp((dot(p - a, inward) - inset) / soft + 0.5, 0.0, 1.0);
}

float triangleCover(vec2 p, vec2 a, vec2 b, vec2 c, float inset, vec2 stride, float pixel) {
    return edgeCover(p, a, b, inset, stride, pixel)
        * edgeCover(p, b, c, inset, stride, pixel)
        * edgeCover(p, c, a, inset, stride, pixel);
}

float arrowCover(vec2 p, float inset, vec2 stride, float pixel) {
    float head = triangleCover(p, vec2(0.0), vec2(0.0, 23.0), vec2(16.5, 16.5), inset, stride, pixel);
    float stem = edgeCover(p, vec2(3.6, 15.0), vec2(8.0, 25.5), inset, stride, pixel)
        * edgeCover(p, vec2(8.0, 25.5), vec2(12.6, 23.6), inset, stride, pixel)
        * edgeCover(p, vec2(12.6, 23.6), vec2(8.2, 13.1), inset, stride, pixel)
        * edgeCover(p, vec2(8.2, 13.1), vec2(3.6, 15.0), 0.0, stride, pixel);
    return max(head, stem);
}

// Premultiplied pointer colour.
vec4 pointerImage(vec2 p, vec2 stride, float pixel) {
    if (POINTER_SHAPE == 1) {
        float body = triangleCover(p, vec2(0.0, -0.6), vec2(0.0, 32.2), vec2(23.8, 23.7), 0.0, stride, pixel)
            * edgeCover(p, vec2(20.6, 32.0), vec2(20.6, 0.0), 0.0, stride, pixel);
        float white = triangleCover(p, vec2(1.0, 0.8), vec2(1.0, 28.2), vec2(20.5, 20.9), 0.0, stride, pixel);
        float rim = triangleCover(p, vec2(4.0, 9.7), vec2(4.0, 24.0), vec2(14.6, 20.3), 0.0, stride, pixel);
        float hole = triangleCover(p, vec2(5.0, 14.9), vec2(5.0, 22.5), vec2(10.7, 20.55), 0.0, stride, pixel);
        float alpha = body * (1.0 - hole);
        return vec4(vec3(min(white * (1.0 - rim), alpha)), alpha);
    }
    float outer = arrowCover(p, 0.0, stride, pixel);
    float inner = arrowCover(p, 1.5, stride, pixel);
    return vec4(vec3(max(outer - inner, 0.0)), outer);
}

// Draws the copies between p1 and p2, oldest first. p0 is the sample before p1.
void smearSegment(vec2 here, vec4 p0, vec4 p1, vec4 p2, float unit, float pixel, inout vec4 colour) {
    vec2 a = p1.xy * umbriel_size;
    vec2 chord = p2.xy * umbriel_size - a;
    float span = length(chord);
    if (p2.z >= TRAIL || span < 0.5 || span > MAX_JUMP) {
        return;
    }
    // Samples are only taken on motion: after a rest, time the stroke from when it left p1.
    float ageStart = min(p1.z, p2.z + 0.040);
    float first = clamp((ageStart - TRAIL) / max(ageStart - p2.z, 0.001), 0.0, 1.0);
    // Continue the circle through the three samples, so curved flicks stay curved.
    vec2 into = a - p0.xy * umbriel_size;
    vec2 bow = vec2(0.0);
    if (dot(into, into) > 1.0 && length(into) < MAX_JUMP && p0.z - p1.z < 0.060) {
        vec2 tangent = into / dot(into, into) + chord / (span * span);
        tangent /= max(length(tangent), 0.000001);
        float bend = dot(tangent, chord) / span;
        bow = (tangent * span - chord * bend) * smoothstep(0.5, 0.8, bend);
    }
    // Skip pixels no copy can reach.
    vec2 from = a + chord * first;
    vec2 live = chord * (1.0 - first);
    float near = clamp(dot(here - from, live) / max(dot(live, live), 0.001), 0.0, 1.0);
    if (length(here - from - live * near) > POINTER_SIZE * 1.2 + 0.25 * length(bow) + span / float(COPIES)) {
        return;
    }
    float stepSize = (1.0 - first) / float(COPIES);
    float weight = span * stepSize / (COVER * POINTER_SIZE);
    for (int i = 0; i < COPIES; ++i) {
        float s = first + (float(i) + 0.5) * stepSize;
        float age = mix(ageStart, p2.z, s) / TRAIL;
        if (age < 1.0) {
            vec2 at = a + chord * s + bow * s * (1.0 - s);
            vec2 stride = (chord + bow * (1.0 - 2.0 * s)) * stepSize;
            float target = OPACITY * (1.0 - age * age);
            vec4 copy = pointerImage((here - at) * unit, stride * unit, pixel)
                * (1.0 - pow(1.0 - target, min(weight, 1.0)));
            colour = copy + colour * (1.0 - copy.a);
        }
    }
}

vec4 cursor(vec2 uv) {
    vec4 source = umbriel_sample(uv);
    if (umbriel_pointer_count < 2) {
        return source;
    }
    vec4 p0 = vec4(0.0);
    vec4 p1 = p0;
    vec4 p2 = p0;
    for (int k = 0; k < 8; ++k) {
        if (k < umbriel_pointer_count) {
            vec4 next = umbriel_pointer_history[k];
            p0 = k == 0 ? next : p1;
            p1 = k == 0 ? next : p2;
            p2 = next;
        }
    }
    // Speed over the last two gaps; the newest alone can be too short to measure.
    float elapsed = min(p1.z - p2.z, 0.040) + min(p0.z - p1.z, 0.040);
    float travel = length((p2.xy - p1.xy) * umbriel_size) + length((p1.xy - p0.xy) * umbriel_size);
    float gate = MIN_SPEED <= 0.0 ? 1.0
        : smoothstep(0.85, 1.15, travel / max(elapsed, 0.008) / MIN_SPEED);
    if (p2.z >= TRAIL || gate <= 0.0) {
        return source;
    }
    vec2 here = uv * umbriel_size;
    float unit = 32.0 / POINTER_SIZE;
    float pixel = unit / max(umbriel_scale, 0.01);
    vec4 smear = vec4(0.0);
    p0 = vec4(0.0);
    p1 = p0;
    p2 = p0;
    for (int k = 0; k < 8; ++k) {
        if (k < umbriel_pointer_count) {
            vec4 next = umbriel_pointer_history[k];
            p0 = k == 0 ? next : p1;
            p1 = k == 0 ? next : p2;
            p2 = next;
            if (k > 0) {
                smearSegment(here, p0, p1, p2, unit, pixel, smear);
            }
        }
    }
    smear *= gate;
    return vec4(smear.rgb * source.a + source.rgb * (1.0 - smear.a), source.a);
}
