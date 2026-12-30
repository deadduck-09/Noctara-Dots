// Umbriel screen effect: weighted grayscale.
// Input and output are premultiplied RGBA.
const vec3 LUMA = vec3(0.2126, 0.7152, 0.0722);

// true: compute luminance in linear light (expects sRGB-encoded pixels).
// false: weighted grayscale directly on the incoming values.
const bool SRGB_LINEAR_LIGHT = false;

float srgbToLinear(float c) {
    return c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4);
}

float linearToSrgb(float c) {
    return c <= 0.0031308 ? c * 12.92 : 1.055 * pow(c, 1.0 / 2.4) - 0.055;
}

vec4 screen(vec2 uv) {
    vec4 color = umbriel_sample(uv);
    float gray;

    if (SRGB_LINEAR_LIGHT) {
        vec3 rgb = color.a > 0.0
            ? clamp(color.rgb / color.a, 0.0, 1.0)
            : vec3(0.0);
        vec3 lin = vec3(srgbToLinear(rgb.r), srgbToLinear(rgb.g), srgbToLinear(rgb.b));
        gray = clamp(linearToSrgb(dot(lin, LUMA)), 0.0, 1.0) * color.a;
    } else {
        gray = dot(color.rgb, LUMA);
    }

    return vec4(vec3(gray), color.a);
}
