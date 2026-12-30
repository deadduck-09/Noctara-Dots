/* keyclack: tiny low-latency mechanical keyboard sounds.
 * Reads key codes only. Nothing typed is logged, stored or transmitted.
 *
 * The synthesis path is a C port of Dusky Click's procedural four-layer
 * keyboard sound engine (thocky_linear, creamy_tactile, crisp_clicky,
 * typewriter, minimal_tick, silent_tactile). It uses the same per-voice
 * transient, pitch-swept body, cavity, ring, stereo placement, randomization,
 * stabilizer, key-release and DC-blocking logic, followed by a 25% full-scale
 * output ceiling.
 */
#define _GNU_SOURCE
#include <pulse/pulseaudio.h>
#include <linux/input.h>
#include <sys/inotify.h>
#include <sys/ioctl.h>
#include <sys/timerfd.h>
#include <dirent.h>
#include <errno.h>
#include <fcntl.h>
#include <math.h>
#include <signal.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>

#ifndef M_PI
#define M_PI 3.14159265358979323846
#endif
#ifndef M_PI_F
#define M_PI_F ((float)M_PI)
#endif
#define TAU_F (2.0f * M_PI_F)

#define RATE 48000
#define CHANNELS 2
#define PRESETS 6
#define VOICES 32
#define KBDS 32
#define DEDUPE_MS 5
#define RECENT_EVENTS 16
#define PLAY_CHUNK 512
#define OUTPUT_CEILING 0.25f   /* hard maximum output amplitude: 25% full scale */
#define FRAME_BYTES ((int)(sizeof(int16_t) * CHANNELS))

#define VOICE_STOP_THRESHOLD 1e-4f
#define DUSKY_REF_RATE 48000.0f
#define DUSKY_MASTER_VOLUME 0.85f
#define DUSKY_STEREO_WIDTH 0.35f
#define DUSKY_RELEASE_VOLUME 0.35f
#define DUSKY_RANDOMIZATION 0.50f
#define DUSKY_STABILIZER_DEPTH 1.00f
#define DUSKY_ENABLE_RELEASE 1

/* -------------------------------------------------------------------------- */
/* Dusky Click procedural engine (ported from dsp.rs)                         */
/* -------------------------------------------------------------------------- */

typedef enum {
    KCLASS_ALPHA = 0,
    KCLASS_SPACE,
    KCLASS_ENTER_BACKSPACE,
    KCLASS_MODIFIER,
    KCLASS_MOUSE
} KeyClass;

typedef struct {
    /* Layer 1: Switch actuation transient (filtered noise burst). */
    float trans_gain, trans_freq_hz, trans_q;
    float trans_attack_ms, trans_decay_ms;
    int trans_highpass;
    /* Optional second micro-burst (click-bar or stabilizer wire tick). */
    float dual_trans_gain, dual_trans_delay_ms, dual_trans_freq_hz;

    /* Layer 2: Bottom-out modal body (pitch-swept damped oscillator). */
    float body_gain, body_start_hz, body_end_hz;
    float body_pitch_ms, body_attack_ms, body_decay_ms;

    /* Layer 3: Housing cavity resonance (bandpass-filtered noise). */
    float cavity_gain, cavity_freq_hz, cavity_q;
    float cavity_attack_ms, cavity_decay_ms;

    /* Layer 4: Optional metallic/mechanical ring partials. */
    float ring_gain, ring_freq1_hz, ring_freq2_hz, ring_decay_ms;

    float output_gain;
    float release_pitch_mult, release_decay_mult;
} PresetSpec;

static const char *const preset_names[PRESETS] = {
    "thocky_linear", "creamy_tactile", "crisp_clicky",
    "typewriter", "minimal_tick", "silent_tactile"
};

static const PresetSpec preset_specs[PRESETS] = {
    /* 0: thocky_linear — deep, woody PBT gasket-mount thock */
    {
        .trans_gain = 0.24f, .trans_freq_hz = 2450.0f, .trans_q = 1.4f,
        .trans_attack_ms = 0.25f, .trans_decay_ms = 2.2f, .trans_highpass = 0,
        .dual_trans_gain = 0.0f, .dual_trans_delay_ms = 0.0f,
        .dual_trans_freq_hz = 2800.0f,
        .body_gain = 0.78f, .body_start_hz = 195.0f, .body_end_hz = 92.0f,
        .body_pitch_ms = 9.0f, .body_attack_ms = 0.60f, .body_decay_ms = 24.0f,
        .cavity_gain = 0.62f, .cavity_freq_hz = 430.0f, .cavity_q = 2.4f,
        .cavity_attack_ms = 0.45f, .cavity_decay_ms = 20.0f,
        .ring_gain = 0.0f, .ring_freq1_hz = 0.0f, .ring_freq2_hz = 0.0f,
        .ring_decay_ms = 1.0f,
        .output_gain = 1.05f, .release_pitch_mult = 1.32f,
        .release_decay_mult = 0.55f
    },
    /* 1: creamy_tactile — marbly, poppy lubed tactile */
    {
        .trans_gain = 0.44f, .trans_freq_hz = 3250.0f, .trans_q = 2.3f,
        .trans_attack_ms = 0.20f, .trans_decay_ms = 2.6f, .trans_highpass = 0,
        .dual_trans_gain = 0.14f, .dual_trans_delay_ms = 1.4f,
        .dual_trans_freq_hz = 2100.0f,
        .body_gain = 0.58f, .body_start_hz = 270.0f, .body_end_hz = 145.0f,
        .body_pitch_ms = 7.5f, .body_attack_ms = 0.45f, .body_decay_ms = 17.5f,
        .cavity_gain = 0.72f, .cavity_freq_hz = 890.0f, .cavity_q = 3.1f,
        .cavity_attack_ms = 0.35f, .cavity_decay_ms = 16.0f,
        .ring_gain = 0.0f, .ring_freq1_hz = 0.0f, .ring_freq2_hz = 0.0f,
        .ring_decay_ms = 1.0f,
        .output_gain = 1.00f, .release_pitch_mult = 1.36f,
        .release_decay_mult = 0.52f
    },
    /* 2: crisp_clicky — box-jade / click-bar crisp mechanical snap */
    {
        .trans_gain = 0.76f, .trans_freq_hz = 5400.0f, .trans_q = 3.6f,
        .trans_attack_ms = 0.12f, .trans_decay_ms = 1.7f, .trans_highpass = 0,
        .dual_trans_gain = 0.46f, .dual_trans_delay_ms = 1.8f,
        .dual_trans_freq_hz = 4100.0f,
        .body_gain = 0.42f, .body_start_hz = 330.0f, .body_end_hz = 185.0f,
        .body_pitch_ms = 6.0f, .body_attack_ms = 0.30f, .body_decay_ms = 13.0f,
        .cavity_gain = 0.56f, .cavity_freq_hz = 1350.0f, .cavity_q = 2.6f,
        .cavity_attack_ms = 0.25f, .cavity_decay_ms = 12.5f,
        .ring_gain = 0.05f, .ring_freq1_hz = 4650.0f, .ring_freq2_hz = 6320.0f,
        .ring_decay_ms = 10.0f,
        .output_gain = 0.96f, .release_pitch_mult = 1.42f,
        .release_decay_mult = 0.48f
    },
    /* 3: typewriter — mechanical hammer strike + platen thud + steel ring */
    {
        .trans_gain = 0.80f, .trans_freq_hz = 4350.0f, .trans_q = 2.8f,
        .trans_attack_ms = 0.10f, .trans_decay_ms = 2.4f, .trans_highpass = 0,
        .dual_trans_gain = 0.36f, .dual_trans_delay_ms = 2.3f,
        .dual_trans_freq_hz = 2950.0f,
        .body_gain = 0.64f, .body_start_hz = 300.0f, .body_end_hz = 128.0f,
        .body_pitch_ms = 8.5f, .body_attack_ms = 0.25f, .body_decay_ms = 22.0f,
        .cavity_gain = 0.54f, .cavity_freq_hz = 740.0f, .cavity_q = 2.2f,
        .cavity_attack_ms = 0.30f, .cavity_decay_ms = 24.0f,
        .ring_gain = 0.16f, .ring_freq1_hz = 2840.0f, .ring_freq2_hz = 4190.0f,
        .ring_decay_ms = 32.0f,
        .output_gain = 0.98f, .release_pitch_mult = 1.28f,
        .release_decay_mult = 0.42f
    },
    /* 4: minimal_tick — tight, ultra-clean precision feedback */
    {
        .trans_gain = 0.46f, .trans_freq_hz = 3600.0f, .trans_q = 2.2f,
        .trans_attack_ms = 0.12f, .trans_decay_ms = 1.1f, .trans_highpass = 1,
        .dual_trans_gain = 0.0f, .dual_trans_delay_ms = 0.0f,
        .dual_trans_freq_hz = 3600.0f,
        .body_gain = 0.34f, .body_start_hz = 430.0f, .body_end_hz = 255.0f,
        .body_pitch_ms = 3.5f, .body_attack_ms = 0.18f, .body_decay_ms = 6.5f,
        .cavity_gain = 0.28f, .cavity_freq_hz = 1120.0f, .cavity_q = 1.8f,
        .cavity_attack_ms = 0.15f, .cavity_decay_ms = 5.5f,
        .ring_gain = 0.0f, .ring_freq1_hz = 0.0f, .ring_freq2_hz = 0.0f,
        .ring_decay_ms = 1.0f,
        .output_gain = 0.92f, .release_pitch_mult = 1.40f,
        .release_decay_mult = 0.50f
    },
    /* 5: silent_tactile — dampened O-ring / quiet studio tactile thud */
    {
        .trans_gain = 0.14f, .trans_freq_hz = 1850.0f, .trans_q = 1.2f,
        .trans_attack_ms = 0.45f, .trans_decay_ms = 2.8f, .trans_highpass = 0,
        .dual_trans_gain = 0.0f, .dual_trans_delay_ms = 0.0f,
        .dual_trans_freq_hz = 1850.0f,
        .body_gain = 0.56f, .body_start_hz = 155.0f, .body_end_hz = 84.0f,
        .body_pitch_ms = 10.0f, .body_attack_ms = 0.85f, .body_decay_ms = 18.0f,
        .cavity_gain = 0.44f, .cavity_freq_hz = 340.0f, .cavity_q = 1.7f,
        .cavity_attack_ms = 0.65f, .cavity_decay_ms = 15.0f,
        .ring_gain = 0.0f, .ring_freq1_hz = 0.0f, .ring_freq2_hz = 0.0f,
        .ring_decay_ms = 1.0f,
        .output_gain = 0.85f, .release_pitch_mult = 1.24f,
        .release_decay_mult = 0.58f
    }
};

typedef struct {
    float a1, a2, a3, k;
    float ic1eq, ic2eq;
} CytomicSvf;

static void svf_reset(CytomicSvf *f) {
    f->ic1eq = 0.0f;
    f->ic2eq = 0.0f;
}

static void svf_configure(CytomicSvf *f, float cutoff_hz, float q, float sr) {
    float hi = sr * 0.44f;
    float hz = cutoff_hz < 25.0f ? 25.0f : cutoff_hz;
    if (hz > hi) hz = hi;
    float g = tanf(M_PI_F * hz / sr);
    float qq = q > 0.35f ? q : 0.35f;
    float k = 1.0f / qq;
    float a1 = 1.0f / (1.0f + g * (g + k));
    float a2 = g * a1;
    float a3 = g * a2;
    f->a1 = a1;
    f->a2 = a2;
    f->a3 = a3;
    f->k = k;
    svf_reset(f);
}

static inline void svf_step(CytomicSvf *f, float v0, float *v1o, float *v2o) {
    float v3 = v0 - f->ic2eq;
    float v1 = f->a1 * f->ic1eq + f->a2 * v3;
    float v2 = f->ic2eq + f->a2 * f->ic1eq + f->a3 * v3;
    f->ic1eq = 2.0f * v1 - f->ic1eq;
    f->ic2eq = 2.0f * v2 - f->ic2eq;
    *v1o = v1;
    *v2o = v2;
}

static inline float svf_bp(CytomicSvf *f, float v0) {
    float v1, v2;
    svf_step(f, v0, &v1, &v2);
    return v1 * f->k;
}

static inline float svf_hp(CytomicSvf *f, float v0) {
    float v1, v2;
    svf_step(f, v0, &v1, &v2);
    return v0 - f->k * v1 - v2;
}

typedef struct { uint64_t state; } XorShift64;

static inline uint64_t xs_next_u64(XorShift64 *r) {
    uint64_t x = r->state;
    x ^= x >> 12;
    x ^= x << 25;
    x ^= x >> 27;
    r->state = x;
    return x * 0x2545F4914F6CDD1DULL;
}

static inline float xs_next_bipolar(XorShift64 *r) {
    uint32_t bits = (uint32_t)(xs_next_u64(r) >> 40);
    return (float)bits * (2.0f / 16777215.0f) - 1.0f;
}

static inline float decay_coeff(float decay_ms, float sr) {
    float ms = decay_ms < 0.2f ? 0.2f : decay_ms;
    float samples = ms * 0.001f * sr;
    if (samples < 1.0f) samples = 1.0f;
    return expf(-1.0f / samples);
}

static inline float attack_step(float attack_ms, float sr) {
    float ms = attack_ms < 0.05f ? 0.05f : attack_ms;
    float samples = ms * 0.001f * sr;
    if (samples < 1.0f) samples = 1.0f;
    return 1.0f / samples;
}

static inline float key_fingerprint(uint16_t code, uint32_t salt) {
    uint32_t x = (uint32_t)code * 0x9E3779B1U ^ salt * 0x85EBCA6BU;
    x ^= x >> 16;
    x *= 0x7FEB352DU;
    x ^= x >> 15;
    return (float)(x & 0xFFFFU) * (2.0f / 65535.0f) - 1.0f;
}

static inline float soft_clip(float x) {
    if (x <= -3.0f) return -1.0f;
    if (x >= 3.0f) return 1.0f;
    float x2 = x * x;
    float y = x * (27.0f + x2) / (27.0f + 9.0f * x2);
    if (y < -1.0f) y = -1.0f;
    if (y > 1.0f) y = 1.0f;
    return y;
}

typedef struct {
    float r, x1, y1;
} DcBlocker;

static void dc_configure(DcBlocker *d, float sr) {
    float cutoff = 15.0f;
    if (sr < 8000.0f) sr = 8000.0f;
    d->r = expf(-TAU_F * cutoff / sr);
    d->x1 = 0.0f;
    d->y1 = 0.0f;
}

static inline float dc_process(DcBlocker *d, float x) {
    float y = x - d->x1 + d->r * d->y1;
    d->x1 = x;
    d->y1 = fabsf(y) < 1e-12f ? 0.0f : y;
    return d->y1;
}

static float clampf(float v, float lo, float hi) {
    if (v < lo) return lo;
    if (v > hi) return hi;
    return v;
}

static KeyClass classify_keycode(uint16_t code) {
    if (code >= 0x110 && code <= 0x11f) return KCLASS_MOUSE;
    if (code == 57) return KCLASS_SPACE;
    if (code == 14 || code == 28 || code == 96) return KCLASS_ENTER_BACKSPACE;
    switch (code) {
    case 15: case 29: case 42: case 54: case 56: case 58:
    case 97: case 100: case 125: case 126: case 127:
        return KCLASS_MODIFIER;
    default:
        return KCLASS_ALPHA;
    }
}

static float keycode_pan_position(uint16_t code) {
    switch (code) {
    case 1: case 41: case 15: case 58: case 42: case 86: case 29:
    case 125: case 56:
        return -0.85f;
    case 2: case 3: case 16: case 17: case 30: case 31: case 44:
    case 45: case 59: case 60:
        return -0.60f;
    case 4: case 5: case 18: case 19: case 32: case 33: case 46:
    case 47: case 61: case 62:
        return -0.35f;
    case 6: case 20: case 34: case 48: case 63:
        return -0.15f;
    case 57: case 7: case 21: case 35: case 49: case 64:
        return 0.0f;
    case 8: case 22: case 36: case 50: case 65:
        return 0.20f;
    case 9: case 10: case 23: case 24: case 37: case 38: case 51:
    case 52: case 66: case 67:
        return 0.45f;
    case 11: case 12: case 13: case 25: case 26: case 27: case 39:
    case 40: case 53: case 68: case 87:
        return 0.70f;
    case 14: case 28: case 43: case 54: case 55: case 97: case 99:
    case 100: case 117: case 119: case 121: case 126: case 127:
    case 88: case 96: case 98:
        return 0.85f;
    default:
        if (code >= 102 && code <= 111) return 0.85f;
        if (code >= 69 && code <= 83) return 0.85f;
        return 0.0f;
    }
}

static void compute_pan_gains(uint16_t code, KeyClass cls, float width,
                              float *gain_l, float *gain_r) {
    width = clampf(width, 0.0f, 1.0f);
    if (width <= 1e-4f) {
        *gain_l = 1.0f;
        *gain_r = 1.0f;
        return;
    }
    float pan_raw = cls == KCLASS_MOUSE ? 0.22f : keycode_pan_position(code);
    float pan = clampf(pan_raw * 0.32f * width, -0.6f, 0.6f);
    float angle = (pan + 1.0f) * (M_PI_F * 0.25f);
    *gain_l = cosf(angle) * 1.41421356237f;
    *gain_r = sinf(angle) * 1.41421356237f;
}

typedef struct {
    int active;
    uint64_t age;
    float last_peak_env;
    float gain_l, gain_r;
    float output_gain;

    /* Layer 1: primary transient */
    float trans_env, trans_attack, trans_attack_step, trans_decay;
    float trans_gain;
    int trans_highpass;
    CytomicSvf trans_svf;

    /* Layer 1b: optional delayed micro-transient */
    uint32_t dual_delay_samples;
    float dual_env, dual_decay, dual_gain;
    CytomicSvf dual_svf;

    /* Layer 2: modal pitch-swept body */
    float body_env, body_attack, body_attack_step, body_decay;
    float body_gain, body_phase, body_freq_cur, body_freq_end;
    float body_pitch_decay;

    /* Layer 3: cavity resonance */
    float cavity_env, cavity_attack, cavity_attack_step, cavity_decay;
    float cavity_gain;
    CytomicSvf cavity_svf;

    /* Layer 4: metallic ring partials */
    float ring_env, ring_decay, ring_gain;
    float ring_phase1, ring_inc1, ring_phase2, ring_inc2;
} Voice;

static Voice voices[VOICES];
static XorShift64 dsp_rng;
static DcBlocker dc_l, dc_r;
static uint64_t voice_counter;
static int active_proc_count;
static int current_profile;
static int stopped;

static void dsp_init(void) {
    memset(voices, 0, sizeof voices);
    dsp_rng.state = 0xD5C11C0048000001ULL;
    voice_counter = 0;
    active_proc_count = 0;
    dc_configure(&dc_l, DUSKY_REF_RATE);
    dc_configure(&dc_r, DUSKY_REF_RATE);
}

static inline float voice_initial_peak_env(const Voice *v) {
    float peak = v->trans_gain;
    if (v->dual_gain > peak) peak = v->dual_gain;
    if (v->body_gain > peak) peak = v->body_gain;
    if (v->cavity_gain > peak) peak = v->cavity_gain;
    if (v->ring_gain > peak) peak = v->ring_gain;
    return peak * v->output_gain;
}

static inline void voice_render_sample(Voice *v, XorShift64 *rng,
                                       float inv_sr, float bp_noise_scale,
                                       float *out_l, float *out_r) {
    float sum = 0.0f;
    float peak_env = 0.0f;

    float noise = xs_next_bipolar(rng);

    if (v->trans_env > VOICE_STOP_THRESHOLD) {
        v->trans_attack += v->trans_attack_step;
        if (v->trans_attack > 1.0f) v->trans_attack = 1.0f;
        float env = v->trans_env * v->trans_attack;
        float filtered = v->trans_highpass ? svf_hp(&v->trans_svf, noise)
                                           : svf_bp(&v->trans_svf, noise) * bp_noise_scale;
        sum += filtered * env * v->trans_gain;
        v->trans_env *= v->trans_decay;
        float p = v->trans_env * v->trans_gain;
        if (p > peak_env) peak_env = p;
    }

    if (v->dual_gain > 0.0f) {
        if (v->dual_delay_samples > 0) {
            v->dual_delay_samples--;
            if (v->dual_gain > peak_env) peak_env = v->dual_gain;
        } else if (v->dual_env > VOICE_STOP_THRESHOLD) {
            float noise2 = xs_next_bipolar(rng);
            float filtered = svf_bp(&v->dual_svf, noise2) * bp_noise_scale;
            sum += filtered * v->dual_env * v->dual_gain;
            v->dual_env *= v->dual_decay;
            float p = v->dual_env * v->dual_gain;
            if (p > peak_env) peak_env = p;
        }
    }

    if (v->body_env > VOICE_STOP_THRESHOLD) {
        v->body_attack += v->body_attack_step;
        if (v->body_attack > 1.0f) v->body_attack = 1.0f;
        float env = v->body_env * v->body_attack;
        float s = sinf(v->body_phase);
        sum += s * env * v->body_gain;

        v->body_phase += TAU_F * v->body_freq_cur * inv_sr;
        if (v->body_phase >= TAU_F) v->body_phase -= TAU_F;
        v->body_freq_cur = v->body_freq_end +
            (v->body_freq_cur - v->body_freq_end) * v->body_pitch_decay;
        v->body_env *= v->body_decay;
        float p = v->body_env * v->body_gain;
        if (p > peak_env) peak_env = p;
    }

    if (v->cavity_env > VOICE_STOP_THRESHOLD) {
        v->cavity_attack += v->cavity_attack_step;
        if (v->cavity_attack > 1.0f) v->cavity_attack = 1.0f;
        float env = v->cavity_env * v->cavity_attack;
        float filtered = svf_bp(&v->cavity_svf, noise) * bp_noise_scale;
        sum += filtered * env * v->cavity_gain;
        v->cavity_env *= v->cavity_decay;
        float p = v->cavity_env * v->cavity_gain;
        if (p > peak_env) peak_env = p;
    }

    if (v->ring_gain > 0.0f && v->ring_env > VOICE_STOP_THRESHOLD) {
        float s = 0.65f * sinf(v->ring_phase1) + 0.35f * sinf(v->ring_phase2);
        sum += s * v->ring_env * v->ring_gain;
        v->ring_phase1 += v->ring_inc1;
        if (v->ring_phase1 >= TAU_F) v->ring_phase1 -= TAU_F;
        v->ring_phase2 += v->ring_inc2;
        if (v->ring_phase2 >= TAU_F) v->ring_phase2 -= TAU_F;
        v->ring_env *= v->ring_decay;
        float p = v->ring_env * v->ring_gain;
        if (p > peak_env) peak_env = p;
    }

    v->last_peak_env = peak_env * v->output_gain;
    if (peak_env <= VOICE_STOP_THRESHOLD) {
        v->active = 0;
        v->last_peak_env = 0.0f;
    }

    float out = sum * v->output_gain;
    *out_l = out * v->gain_l;
    *out_r = out * v->gain_r;
}

static void recount_active(void) {
    int count = 0;
    for (int i = 0; i < VOICES; i++)
        if (voices[i].active) count++;
    active_proc_count = count;
}

static int find_quietest_proc_voice(void) {
    int best = -1;
    for (int i = 0; i < VOICES; i++) {
        if (!voices[i].active) continue;
        if (best < 0 || voices[i].last_peak_env < voices[best].last_peak_env ||
            (voices[i].last_peak_env == voices[best].last_peak_env &&
             voices[i].age < voices[best].age))
            best = i;
    }
    return best;
}

static int allocate_proc_voice_slot(void) {
    if (active_proc_count < VOICES) {
        for (int i = 0; i < VOICES; i++)
            if (!voices[i].active) return i;
    }
    int q = find_quietest_proc_voice();
    if (q >= 0) return q;
    for (int i = 0; i < VOICES; i++)
        if (!voices[i].active) return i;
    return 0;
}

static void clear_voices(void) {
    memset(voices, 0, sizeof voices);
    active_proc_count = 0;
    memset(&dc_l, 0, sizeof dc_l);
    memset(&dc_r, 0, sizeof dc_r);
    dc_configure(&dc_l, DUSKY_REF_RATE);
    dc_configure(&dc_r, DUSKY_REF_RATE);
}

static void trigger_mouse_voice(Voice *v, int is_release, float stroke_pitch,
                                float stroke_timbre, float stroke_gain,
                                float stroke_decay, float sr) {
    float pitch = stroke_pitch * (is_release ? 1.28f : 1.0f);
    float gain_scale = stroke_gain * (is_release ? 0.42f : 0.82f);
    v->output_gain = gain_scale;

    v->trans_gain = 0.85f;
    v->trans_env = 1.0f;
    v->trans_attack = 0.0f;
    v->trans_attack_step = attack_step(0.10f, sr);
    v->trans_decay = decay_coeff((is_release ? 0.9f : 1.4f) * stroke_decay, sr);
    v->trans_highpass = 0;
    svf_configure(&v->trans_svf, 4900.0f * pitch, 3.8f, sr);

    v->body_gain = 0.22f;
    v->body_env = 1.0f;
    v->body_attack = 0.0f;
    v->body_attack_step = attack_step(0.15f, sr);
    v->body_decay = decay_coeff((is_release ? 3.5f : 5.5f) * stroke_decay, sr);
    v->body_freq_cur = 520.0f * pitch;
    v->body_freq_end = 260.0f * pitch;
    v->body_pitch_decay = decay_coeff(2.5f, sr);

    v->cavity_gain = 0.26f;
    v->cavity_env = 1.0f;
    v->cavity_attack = 0.0f;
    v->cavity_attack_step = attack_step(0.15f, sr);
    v->cavity_decay = decay_coeff(4.5f * stroke_decay, sr);
    svf_configure(&v->cavity_svf, 1950.0f * stroke_timbre, 2.2f, sr);

    v->last_peak_env = voice_initial_peak_env(v);
}

static void trigger_procedural(int is_release, uint16_t code) {
    if (is_release && !DUSKY_ENABLE_RELEASE) return;

    int slot = allocate_proc_voice_slot();
    voice_counter++;
    uint64_t age = voice_counter;

    const float sr = (float)RATE;
    const float inv_sr = 1.0f / sr;
    const float rand_amt = DUSKY_RANDOMIZATION;

    float key_pitch_fp = 1.0f + 0.025f * key_fingerprint(code, 1);
    float key_cavity_fp = 1.0f + 0.030f * key_fingerprint(code, 2);
    float stroke_pitch = 1.0f + xs_next_bipolar(&dsp_rng) * 0.055f * rand_amt;
    float stroke_timbre = 1.0f + xs_next_bipolar(&dsp_rng) * 0.065f * rand_amt;
    float stroke_gain = 1.0f + xs_next_bipolar(&dsp_rng) * 0.14f * rand_amt;
    float stroke_decay = 1.0f + xs_next_bipolar(&dsp_rng) * 0.05f * rand_amt;

    KeyClass cls = classify_keycode(code);
    float gain_l, gain_r;
    compute_pan_gains(code, cls, DUSKY_STEREO_WIDTH, &gain_l, &gain_r);

    Voice v;
    memset(&v, 0, sizeof v);
    v.active = 1;
    v.age = age;
    v.gain_l = gain_l;
    v.gain_r = gain_r;

    if (cls == KCLASS_MOUSE) {
        trigger_mouse_voice(&v, is_release, stroke_pitch, stroke_timbre,
                            stroke_gain, stroke_decay, sr);
        voices[slot] = v;
        recount_active();
        return;
    }

    const PresetSpec *spec = &preset_specs[current_profile];
    float stab = clampf(DUSKY_STABILIZER_DEPTH, 0.50f, 1.50f);

    float class_pitch, class_decay, class_gain;
    int add_stab_tick = 0;
    if (cls == KCLASS_SPACE) {
        class_pitch = clampf(1.0f - 0.30f * stab, 0.55f, 0.92f);
        class_decay = 1.0f + 0.36f * stab;
        class_gain = 1.0f + 0.22f * stab;
        add_stab_tick = !is_release;
    } else if (cls == KCLASS_ENTER_BACKSPACE) {
        class_pitch = clampf(1.0f - 0.18f * stab, 0.68f, 0.95f);
        class_decay = 1.0f + 0.20f * stab;
        class_gain = 1.0f + 0.14f * stab;
    } else if (cls == KCLASS_MODIFIER) {
        class_pitch = 0.90f;
        class_decay = 1.06f;
        class_gain = 0.88f;
    } else {
        class_pitch = 1.0f;
        class_decay = 1.0f;
        class_gain = 1.0f;
    }

    float rel_pitch = is_release ? spec->release_pitch_mult : 1.0f;
    float rel_decay = is_release ? spec->release_decay_mult : 1.0f;
    float rel_gain = is_release ? clampf(DUSKY_RELEASE_VOLUME, 0.10f, 0.80f) : 1.0f;

    float pitch_mult = class_pitch * key_pitch_fp * stroke_pitch * rel_pitch;
    float decay_mult = class_decay * stroke_decay * rel_decay;
    float timbre_mult = sqrtf(class_pitch) * key_cavity_fp * stroke_timbre *
                        sqrtf(rel_pitch);

    v.output_gain = spec->output_gain * class_gain * stroke_gain * rel_gain;

    /* Layer 1: actuation transient. */
    if (spec->trans_gain > 0.0f) {
        v.trans_gain = spec->trans_gain;
        v.trans_env = 1.0f;
        v.trans_attack = 0.0f;
        v.trans_attack_step = attack_step(spec->trans_attack_ms, sr);
        v.trans_decay = decay_coeff(spec->trans_decay_ms * decay_mult, sr);
        v.trans_highpass = spec->trans_highpass;
        svf_configure(&v.trans_svf, spec->trans_freq_hz * timbre_mult,
                      spec->trans_q, sr);
    }

    /* Layer 1b: dual burst (preset click-bar or Spacebar stabilizer tick). */
    if (!is_release && spec->dual_trans_gain > 0.0f) {
        v.dual_gain = spec->dual_trans_gain;
        v.dual_delay_samples = (uint32_t)lrintf(spec->dual_trans_delay_ms *
                                                0.001f * sr);
        if (v.dual_delay_samples < 1) v.dual_delay_samples = 1;
        v.dual_env = 1.0f;
        v.dual_decay = decay_coeff(1.6f * stroke_decay, sr);
        svf_configure(&v.dual_svf, spec->dual_trans_freq_hz * timbre_mult,
                      2.8f, sr);
    } else if (add_stab_tick) {
        v.dual_gain = 0.16f * stab;
        v.dual_delay_samples = (uint32_t)lrintf(0.0024f * sr);
        if (v.dual_delay_samples < 1) v.dual_delay_samples = 1;
        v.dual_env = 1.0f;
        v.dual_decay = decay_coeff(1.9f * stroke_decay, sr);
        svf_configure(&v.dual_svf, 2950.0f * stroke_timbre, 2.4f, sr);
    }

    /* Layer 2: bottom-out modal body (softer on key-up release). */
    if (spec->body_gain > 0.0f) {
        v.body_gain = spec->body_gain * (is_release ? 0.55f : 1.0f);
        v.body_env = 1.0f;
        v.body_attack = 0.0f;
        v.body_attack_step = attack_step(spec->body_attack_ms, sr);
        v.body_decay = decay_coeff(spec->body_decay_ms * decay_mult, sr);
        v.body_freq_cur = spec->body_start_hz * pitch_mult;
        v.body_freq_end = spec->body_end_hz * pitch_mult;
        v.body_pitch_decay = decay_coeff(spec->body_pitch_ms * rel_decay, sr);
    }

    /* Layer 3: housing cavity resonance. */
    if (spec->cavity_gain > 0.0f) {
        v.cavity_gain = spec->cavity_gain;
        v.cavity_env = 1.0f;
        v.cavity_attack = 0.0f;
        v.cavity_attack_step = attack_step(spec->cavity_attack_ms, sr);
        v.cavity_decay = decay_coeff(spec->cavity_decay_ms * decay_mult, sr);
        svf_configure(&v.cavity_svf, spec->cavity_freq_hz * timbre_mult,
                      spec->cavity_q, sr);
    }

    /* Layer 4: metallic ring (typewriter Enter carriage accent). */
    int enter_carriage_accent = !is_release && current_profile == 3 &&
        (code == 28 || code == 96);
    if (spec->ring_gain > 0.0f && !is_release) {
        v.ring_gain = spec->ring_gain * (enter_carriage_accent ? 1.75f : 1.0f);
        v.ring_env = 1.0f;
        float ring_decay_ms = spec->ring_decay_ms * stroke_decay *
                              (enter_carriage_accent ? 1.6f : 1.0f);
        v.ring_decay = decay_coeff(ring_decay_ms, sr);
        float f1 = spec->ring_freq1_hz * stroke_pitch *
                   (enter_carriage_accent ? 0.82f : 1.0f);
        float f2 = spec->ring_freq2_hz * stroke_pitch *
                   (enter_carriage_accent ? 0.85f : 1.0f);
        float max_hz = sr * 0.44f;
        f1 = clampf(f1, 200.0f, max_hz);
        f2 = clampf(f2, 200.0f, max_hz);
        v.ring_inc1 = TAU_F * f1 * inv_sr;
        v.ring_inc2 = TAU_F * f2 * inv_sr;
    }

    v.last_peak_env = voice_initial_peak_env(&v);
    voices[slot] = v;
    recount_active();
}

static void play_key(int up, uint16_t code) {
    if (stopped) return;
    trigger_procedural(up, code);
}

static void render_frames(int16_t *out, unsigned nframes) {
    if (active_proc_count == 0 &&
        fabsf(dc_l.y1) < 1e-7f && fabsf(dc_l.x1) < 1e-7f &&
        fabsf(dc_r.y1) < 1e-7f && fabsf(dc_r.x1) < 1e-7f) {
        memset(out, 0, (size_t)nframes * FRAME_BYTES);
        return;
    }

    const float master_vol = DUSKY_MASTER_VOLUME;
    const float inv_sr = 1.0f / (float)RATE;
    const float bp_noise_scale = sqrtf((float)RATE / DUSKY_REF_RATE);
    const long out_limit = (long)(OUTPUT_CEILING * 32767.0f);

    for (unsigned f = 0; f < nframes; f++) {
        float l = 0.0f, r = 0.0f;
        if (active_proc_count > 0) {
            for (int i = 0; i < VOICES; i++) {
                if (!voices[i].active) continue;
                float vl, vr;
                voice_render_sample(&voices[i], &dsp_rng, inv_sr,
                                    bp_noise_scale, &vl, &vr);
                l += vl;
                r += vr;
            }
        }
        float out_l = soft_clip(dc_process(&dc_l, l * master_vol));
        float out_r = soft_clip(dc_process(&dc_r, r * master_vol));
        long il = lrintf(out_l * OUTPUT_CEILING * 32767.0f);
        long ir = lrintf(out_r * OUTPUT_CEILING * 32767.0f);
        if (il > out_limit) il = out_limit;
        if (il < -out_limit) il = -out_limit;
        if (ir > out_limit) ir = out_limit;
        if (ir < -out_limit) ir = -out_limit;
        out[2 * f] = (int16_t)il;
        out[2 * f + 1] = (int16_t)ir;
    }
    recount_active();
}

/* -------------------------------------------------------------------------- */
/* Audio output and PipeWire/Pulse connection                                 */
/* -------------------------------------------------------------------------- */

static pa_mainloop *mainloop;
static pa_mainloop_api *api;
static pa_context *context;
static pa_stream *stream;
static int sink_usable;
static uint64_t sink_gen;
static int sink_info_seen;
static int timer_fd = -1;
static pa_io_event *timer_ev;

static void arm_timer(unsigned ms) {
    if (timer_fd < 0) return;
    struct itimerspec its;
    memset(&its, 0, sizeof its);
    its.it_value.tv_sec = ms / 1000;
    its.it_value.tv_nsec = (long)(ms % 1000) * 1000000L;
    if (timerfd_settime(timer_fd, 0, &its, NULL) < 0) { /* retry on the next event */ }
}

static void unref_stream_cb(pa_mainloop_api *a, void *u) {
    (void)a;
    pa_stream_unref((pa_stream *)u);
}

static void unref_context_cb(pa_mainloop_api *a, void *u) {
    (void)a;
    pa_context_unref((pa_context *)u);
}

static void stream_write_audio(pa_stream *s, size_t bytes) {
    int16_t out[PLAY_CHUNK * CHANNELS];
    while (bytes >= (size_t)FRAME_BYTES) {
        size_t frames = bytes / (size_t)FRAME_BYTES;
        if (frames > PLAY_CHUNK) frames = PLAY_CHUNK;
        render_frames(out, (unsigned)frames);
        size_t nb = frames * (size_t)FRAME_BYTES;
        if (pa_stream_write(s, out, nb, NULL, 0, PA_SEEK_RELATIVE) < 0) break;
        bytes -= nb;
    }
}

static void stream_write_cb(pa_stream *s, size_t bytes, void *u) {
    (void)u;
    if (s != stream) return;
    stream_write_audio(s, bytes);
}

/* Detach the current stream and release it after returning to the main loop. */
static void detach_stream(void) {
    pa_stream *s = stream;
    if (!s) return;
    stream = NULL;
    pa_stream_set_write_callback(s, NULL, NULL);
    pa_stream_set_state_callback(s, NULL, NULL);
    pa_stream_disconnect(s);
    pa_mainloop_api_once(api, unref_stream_cb, s);
    clear_voices();
}

static void normalize_stream_volume(pa_stream *s) {
    if (!context || s != stream) return;
    uint32_t idx = pa_stream_get_index(s);
    const pa_sample_spec *ss = pa_stream_get_sample_spec(s);
    if (idx == PA_INVALID_INDEX || !ss) return;
    pa_cvolume vol;
    pa_cvolume_init(&vol);
    pa_cvolume_set(&vol, ss->channels, PA_VOLUME_NORM);
    pa_operation *op = pa_context_set_sink_input_volume(context, idx, &vol, NULL, NULL);
    if (op) pa_operation_unref(op);
}

static void stream_state_cb(pa_stream *s, void *u) {
    (void)u;
    if (s != stream) return;
    pa_stream_state_t st = pa_stream_get_state(s);
    if (st == PA_STREAM_READY) {
        /* PulseAudio's stream restore defaults media.role=event streams to
         * 25% volume (-36 dB), which would stack on top of our 25% digital
         * ceiling. Run the stream at unity so the sample ceiling is the
         * actual maximum output level. */
        normalize_stream_volume(s);
        const pa_buffer_attr *a = pa_stream_get_buffer_attr(s);
        if (a)
            fprintf(stderr, "keyclack: audio ready (buffer %u frames = %.1f ms, minreq %u frames)\n",
                    a->tlength / (unsigned)FRAME_BYTES,
                    1000.0 * (double)(a->tlength / (unsigned)FRAME_BYTES) / RATE,
                    a->minreq / (unsigned)FRAME_BYTES);
        if (!sink_usable || stopped) {
            pa_operation *op = pa_stream_cork(s, 1, NULL, NULL);
            if (op) pa_operation_unref(op);
        } else {
            size_t w = pa_stream_writable_size(s);
            if (w != (size_t)-1 && w > 0) stream_write_audio(s, w);
        }
    } else if (st == PA_STREAM_FAILED || st == PA_STREAM_TERMINATED) {
        fprintf(stderr, "keyclack: audio stream lost; retrying\n");
        detach_stream();
        arm_timer(250);
    }
}

static void create_stream(void) {
    if (!context || stream || pa_context_get_state(context) != PA_CONTEXT_READY) return;
    pa_proplist *pl = pa_proplist_new();
    if (!pl) return;
    pa_proplist_sets(pl, PA_PROP_APPLICATION_NAME, "Keyclack");
    pa_proplist_sets(pl, PA_PROP_APPLICATION_ID, "dev.noctara.keyclack");
    pa_proplist_sets(pl, PA_PROP_MEDIA_ROLE, "event");
    pa_proplist_sets(pl, PA_PROP_MEDIA_NAME, "key sounds");

    pa_sample_spec ss = { PA_SAMPLE_S16LE, RATE, CHANNELS };
    pa_stream *s = pa_stream_new_with_proplist(context, "key sounds", &ss, NULL, pl);
    pa_proplist_free(pl);
    if (!s) {
        fprintf(stderr, "keyclack: cannot create audio stream; retrying\n");
        arm_timer(250);
        return;
    }
    stream = s;
    pa_stream_set_write_callback(s, stream_write_cb, NULL);
    pa_stream_set_state_callback(s, stream_state_cb, NULL);

    /* PipeWire settles on a 256-frame (5.33 ms) graph quantum here with a
     * 3-quantum (16 ms) stream buffer. prebuf=0 avoids startup prebuffering;
     * silence is written continuously while uncorked, so there is no resume
     * latency during normal typing. */
    pa_buffer_attr ba;
    ba.maxlength = 4096U * (uint32_t)FRAME_BYTES;
    ba.tlength = 1024U * (uint32_t)FRAME_BYTES;
    ba.prebuf = 0;
    ba.minreq = (uint32_t)-1;
    ba.fragsize = (uint32_t)-1;
    if (pa_stream_connect_playback(s, NULL, &ba, PA_STREAM_ADJUST_LATENCY, NULL, NULL) < 0) {
        fprintf(stderr, "keyclack: cannot connect audio stream; retrying\n");
        detach_stream();
        arm_timer(250);
    }
}

static void apply_sink_state(void) {
    if (!stream || pa_stream_get_state(stream) != PA_STREAM_READY) return;
    pa_operation *op;
    if (sink_usable && !stopped) {
        op = pa_stream_cork(stream, 0, NULL, NULL);
        if (op) pa_operation_unref(op);
    } else {
        clear_voices();
        op = pa_stream_cork(stream, 1, NULL, NULL);
        if (op) pa_operation_unref(op);
        op = pa_stream_flush(stream, NULL, NULL);
        if (op) pa_operation_unref(op);
    }
}

static void set_sink_usable(int usable) {
    usable = !!usable;
    if (usable == sink_usable) return;
    sink_usable = usable;
    fprintf(stderr, "keyclack: sink %s\n", usable ? "usable" : "unavailable");
    apply_sink_state();
}

static void sink_info_cb(pa_context *c, const pa_sink_info *i, int eol, void *u) {
    (void)c;
    if ((uint64_t)(uintptr_t)u != sink_gen) return;
    if (eol < 0) { set_sink_usable(0); return; }
    if (eol) { if (!sink_info_seen) set_sink_usable(0); return; }
    if (!i) { set_sink_usable(0); return; }
    sink_info_seen = 1;
    int usable = !i->mute &&
                 pa_cvolume_max(&i->volume) > PA_VOLUME_MUTED &&
                 strcmp(i->name, "auto_null") != 0 &&
                 !(i->active_port && i->active_port->available == PA_PORT_AVAILABLE_NO);
    set_sink_usable(usable);
}

static void server_info_cb(pa_context *c, const pa_server_info *i, void *u) {
    uint64_t gen = (uint64_t)(uintptr_t)u;
    if (gen != sink_gen) return;
    if (!i || !i->default_sink_name) { set_sink_usable(0); return; }
    sink_info_seen = 0;
    pa_operation *op = pa_context_get_sink_info_by_name(c, i->default_sink_name,
                                                       sink_info_cb, u);
    if (op) pa_operation_unref(op);
    else set_sink_usable(0);
}

static void check_sink(void) {
    if (!context || pa_context_get_state(context) != PA_CONTEXT_READY) return;
    uint64_t gen = ++sink_gen;
    pa_operation *op = pa_context_get_server_info(context, server_info_cb,
                                                  (void *)(uintptr_t)gen);
    if (op) pa_operation_unref(op);
    else set_sink_usable(0);
}

static void subscription_cb(pa_context *c, pa_subscription_event_type_t t,
                            uint32_t idx, void *u) {
    (void)c; (void)idx; (void)u;
    pa_subscription_event_type_t type = t & PA_SUBSCRIPTION_EVENT_TYPE_MASK;
    if (type == PA_SUBSCRIPTION_EVENT_NEW || type == PA_SUBSCRIPTION_EVENT_CHANGE ||
        type == PA_SUBSCRIPTION_EVENT_REMOVE)
        check_sink();
}

static void context_state_cb(pa_context *c, void *u) {
    (void)u;
    if (c != context) return;
    pa_context_state_t st = pa_context_get_state(c);
    if (st == PA_CONTEXT_READY) {
        fprintf(stderr, "keyclack: connected to PipeWire/Pulse\n");
        pa_context_set_subscribe_callback(c, subscription_cb, NULL);
        pa_operation *op = pa_context_subscribe(c,
            PA_SUBSCRIPTION_MASK_SERVER | PA_SUBSCRIPTION_MASK_SINK |
            PA_SUBSCRIPTION_MASK_CARD, NULL, NULL);
        if (op) pa_operation_unref(op);
        check_sink();
        if (!stream) create_stream();
    } else if (st == PA_CONTEXT_FAILED || st == PA_CONTEXT_TERMINATED) {
        fprintf(stderr, "keyclack: audio connection lost; reconnecting\n");
        context = NULL;
        sink_usable = 0;
        sink_gen++;
        detach_stream();
        pa_context_set_state_callback(c, NULL, NULL);
        pa_context_set_subscribe_callback(c, NULL, NULL);
        pa_mainloop_api_once(api, unref_context_cb, c);
        arm_timer(500);
    }
}

static void start_context(void) {
    if (context) return;
    pa_proplist *pl = pa_proplist_new();
    if (pl) {
        pa_proplist_sets(pl, PA_PROP_APPLICATION_NAME, "Keyclack");
        pa_proplist_sets(pl, PA_PROP_APPLICATION_ID, "dev.noctara.keyclack");
    }
    pa_context *c = pa_context_new_with_proplist(api, "Keyclack", pl);
    if (pl) pa_proplist_free(pl);
    if (!c) {
        fprintf(stderr, "keyclack: cannot allocate audio context; retrying\n");
        arm_timer(1000);
        return;
    }
    context = c;
    pa_context_set_state_callback(c, context_state_cb, NULL);
    if (pa_context_connect(c, NULL, PA_CONTEXT_NOFLAGS, NULL) < 0) {
        fprintf(stderr, "keyclack: cannot connect to PipeWire/Pulse; retrying\n");
        context = NULL;
        pa_context_set_state_callback(c, NULL, NULL);
        pa_context_unref(c);
        arm_timer(500);
    }
}

static void timer_cb(pa_mainloop_api *a, pa_io_event *e, int fd,
                     pa_io_event_flags_t f, void *u) {
    (void)a; (void)e; (void)f; (void)u;
    uint64_t expirations;
    while (read(fd, &expirations, sizeof expirations) == (ssize_t)sizeof expirations) { }
    if (!context) start_context();
    else if (!stream) create_stream();
    else check_sink();
}

/* -------------------------------------------------------------------------- */
/* Profile reload and keyboard input (evdev + inotify)                        */
/* -------------------------------------------------------------------------- */

typedef struct {
    int fd;
    char name[32];
    pa_io_event *ev;
    int dropping;
} Keyboard;

static Keyboard kbs[KBDS];
static int ino_fd = -1;
static pa_io_event *ino_ev;
static struct {
    uint64_t ms;
    uint16_t code;
    uint8_t value, valid;
} recent[RECENT_EVENTS];
static unsigned recent_pos;

static int preset_from_name(const char *s) {
    for (int i = 0; i < PRESETS; i++)
        if (!strcmp(s, preset_names[i])) return i;
    /* Backwards-compatible names from the original bank synthesizer. */
    if (!strcmp(s, "brown")) return 0; /* thocky_linear */
    if (!strcmp(s, "blue")) return 2;  /* crisp_clicky */
    if (!strcmp(s, "red")) return 5;   /* silent_tactile */
    return 0;
}

static void load_choice(void) {
    const char *home = getenv("HOME");
    char path[512], s[32] = "";
    snprintf(path, sizeof path, "%s/.config/keyclack/switch", home ? home : "");
    FILE *f = fopen(path, "r");
    if (f) {
        if (fscanf(f, "%31s", s) != 1) s[0] = '\0';
        fclose(f);
    }
    if (!strcmp(s, "stop")) {
        if (!stopped) {
            stopped = 1;
            fprintf(stderr, "keyclack: stopped\n");
            apply_sink_state();
        }
        return;
    }
    int chosen = preset_from_name(s);
    if (stopped) {
        stopped = 0;
        current_profile = chosen;
        fprintf(stderr, "keyclack: profile %s\n", preset_names[current_profile]);
        apply_sink_state();
    } else if (chosen != current_profile) {
        current_profile = chosen;
        fprintf(stderr, "keyclack: profile %s\n", preset_names[current_profile]);
    }
}

static void reload_cb(pa_mainloop_api *a, pa_signal_event *e, int sig, void *u) {
    (void)a; (void)e; (void)sig; (void)u;
    load_choice();
}

static uint64_t monotonic_ms(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (uint64_t)ts.tv_sec * 1000ULL + (uint64_t)ts.tv_nsec / 1000000ULL;
}

static int is_duplicate(uint16_t code, uint8_t value, uint64_t now) {
    for (unsigned i = 0; i < RECENT_EVENTS; i++) {
        if (recent[i].valid && recent[i].code == code && recent[i].value == value &&
            now >= recent[i].ms && now - recent[i].ms <= DEDUPE_MS)
            return 1;
    }
    recent[recent_pos].ms = now;
    recent[recent_pos].code = code;
    recent[recent_pos].value = value;
    recent[recent_pos].valid = 1;
    recent_pos = (recent_pos + 1) % RECENT_EVENTS;
    return 0;
}

static void close_kb(int idx) {
    Keyboard *k = &kbs[idx];
    if (k->ev) { api->io_free(k->ev); k->ev = NULL; }
    if (k->fd >= 0) { close(k->fd); k->fd = -1; }
    k->name[0] = '\0';
    k->dropping = 0;
}

static void close_kb_by_name(const char *name) {
    for (int i = 0; i < KBDS; i++)
        if (kbs[i].fd >= 0 && !strcmp(kbs[i].name, name)) close_kb(i);
}

static void key_cb(pa_mainloop_api *a, pa_io_event *e, int fd,
                   pa_io_event_flags_t f, void *u) {
    (void)a; (void)e; (void)f;
    int idx = (int)(intptr_t)u;
    struct input_event ev[64];
    for (int reads = 0; reads < 64; reads++) {
        ssize_t r = read(fd, ev, sizeof ev);
        if (r > 0) {
            size_t count = (size_t)r / sizeof ev[0];
            for (size_t i = 0; i < count; i++) {
                if (ev[i].type == EV_SYN) {
                    if (ev[i].code == SYN_DROPPED) kbs[idx].dropping = 1;
                    else if (ev[i].code == SYN_REPORT) kbs[idx].dropping = 0;
                    continue;
                }
                if (kbs[idx].dropping || ev[i].type != EV_KEY) continue;
                if (ev[i].code == 0 || ev[i].code >= BTN_MISC) continue;
                if (ev[i].value != 0 && ev[i].value != 1) continue; /* repeats = 2 */
                uint16_t code = (uint16_t)ev[i].code;
                uint8_t value = (uint8_t)ev[i].value;
                uint64_t now = monotonic_ms();
                if (is_duplicate(code, value, now)) continue;
                if (sink_usable && !stopped) play_key(value == 0, code);
            }
            continue;
        }
        if (r == 0) { close_kb(idx); return; }
        if (errno == EINTR) continue;
        if (errno == EAGAIN || errno == EWOULDBLOCK) return;
        close_kb(idx);
        return;
    }
}

static void open_kb(const char *name) {
    if (strncmp(name, "event", 5) || name[5] < '0' || name[5] > '9') return;
    int slot = -1;
    for (int i = 0; i < KBDS; i++) {
        if (kbs[i].fd >= 0 && !strcmp(kbs[i].name, name)) return;
        if (kbs[i].fd < 0 && slot < 0) slot = i;
    }
    if (slot < 0) return;

    char path[300];
    snprintf(path, sizeof path, "/dev/input/%s", name);
    int fd = open(path, O_RDONLY | O_NONBLOCK | O_CLOEXEC);
    if (fd < 0) return;
    unsigned char bits[(KEY_MAX / 8) + 1];
    memset(bits, 0, sizeof bits);
#define HAS_KEY(k) (bits[(k) / 8] & (1U << ((k) % 8)))
    if (ioctl(fd, EVIOCGBIT(EV_KEY, sizeof bits), bits) < 0 ||
        !HAS_KEY(KEY_A) || !HAS_KEY(KEY_SPACE)) {
        close(fd);
        return;
    }
#undef HAS_KEY
    kbs[slot].fd = fd;
    kbs[slot].dropping = 0;
    snprintf(kbs[slot].name, sizeof kbs[slot].name, "%s", name);
    kbs[slot].ev = api->io_new(api, fd, PA_IO_EVENT_INPUT, key_cb,
                               (void *)(intptr_t)slot);
    if (!kbs[slot].ev) close_kb(slot);
}

static void open_all_kbs(void) {
    DIR *d = opendir("/dev/input");
    if (!d) return;
    struct dirent *de;
    while ((de = readdir(d)))
        if (de->d_name[0] == 'e') open_kb(de->d_name);
    closedir(d);
}

static void inotify_cb(pa_mainloop_api *a, pa_io_event *e, int fd,
                       pa_io_event_flags_t f, void *u) {
    (void)a; (void)e; (void)f; (void)u;
    char buf[4096] __attribute__((aligned(__alignof__(struct inotify_event))));
    for (int reads = 0; reads < 64; reads++) {
        ssize_t r = read(fd, buf, sizeof buf);
        if (r < 0) {
            if (errno == EINTR) continue;
            if (errno == EAGAIN || errno == EWOULDBLOCK) return;
            return;
        }
        if (r == 0) return;
        for (char *p = buf; p < buf + r; ) {
            struct inotify_event *ie = (struct inotify_event *)p;
            if (ie->mask & IN_Q_OVERFLOW) {
                open_all_kbs();
            } else if (ie->len && ie->name[0]) {
                if (ie->mask & IN_DELETE) close_kb_by_name(ie->name);
                else if (ie->mask & (IN_CREATE | IN_ATTRIB | IN_MOVED_TO)) open_kb(ie->name);
            }
            p += sizeof *ie + ie->len;
        }
    }
}

static void quit_cb(pa_mainloop_api *a, pa_signal_event *e, int sig, void *u) {
    (void)e; (void)sig; (void)u;
    a->quit(a, 0);
}

int main(void) {
    signal(SIGPIPE, SIG_IGN);
    for (int i = 0; i < KBDS; i++) kbs[i].fd = -1;

    dsp_init();
    load_choice();

    mainloop = pa_mainloop_new();
    if (!mainloop) return 1;
    api = pa_mainloop_get_api(mainloop);

    timer_fd = timerfd_create(CLOCK_MONOTONIC, TFD_NONBLOCK | TFD_CLOEXEC);
    if (timer_fd < 0) return 1;
    timer_ev = api->io_new(api, timer_fd, PA_IO_EVENT_INPUT, timer_cb, NULL);
    if (!timer_ev) return 1;

    if (pa_signal_init(api) < 0) return 1;
    pa_signal_new(SIGUSR1, reload_cb, NULL);
    pa_signal_new(SIGINT, quit_cb, NULL);
    pa_signal_new(SIGTERM, quit_cb, NULL);

    ino_fd = inotify_init1(IN_NONBLOCK | IN_CLOEXEC);
    if (ino_fd >= 0) {
        if (inotify_add_watch(ino_fd, "/dev/input",
                              IN_CREATE | IN_ATTRIB | IN_MOVED_TO | IN_DELETE) < 0)
            fprintf(stderr, "keyclack: cannot watch /dev/input; hotplug disabled\n");
        ino_ev = api->io_new(api, ino_fd, PA_IO_EVENT_INPUT, inotify_cb, NULL);
        if (!ino_ev) { close(ino_fd); ino_fd = -1; }
    } else {
        fprintf(stderr, "keyclack: cannot watch /dev/input; hotplug disabled\n");
    }

    open_all_kbs();
    start_context();

    int ret = 0;
    pa_mainloop_run(mainloop, &ret);

    for (int i = 0; i < KBDS; i++)
        if (kbs[i].fd >= 0) close_kb(i);
    if (ino_ev) api->io_free(ino_ev);
    if (ino_fd >= 0) close(ino_fd);
    if (timer_ev) api->io_free(timer_ev);
    if (timer_fd >= 0) close(timer_fd);
    if (stream) {
        pa_stream *s = stream;
        stream = NULL;
        pa_stream_set_write_callback(s, NULL, NULL);
        pa_stream_set_state_callback(s, NULL, NULL);
        pa_stream_disconnect(s);
        pa_stream_unref(s);
    }
    if (context) {
        pa_context *c = context;
        context = NULL;
        pa_context_set_state_callback(c, NULL, NULL);
        pa_context_set_subscribe_callback(c, NULL, NULL);
        pa_context_disconnect(c);
        pa_context_unref(c);
    }
    pa_signal_done();
    pa_mainloop_free(mainloop);
    return ret;
}
