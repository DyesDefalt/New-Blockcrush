#!/usr/bin/env python3
"""Deterministic procedural audio generator for KuboSnap (com.kubosnap.app).

Synthesizes 100% original, warm, tactile wooden/marimba-inspired puzzle SFX and
two seamless 16-second pentatonic ambient music loops using Python stdlib only
(`math`, `os`, `pathlib`, `struct`, `wave`).

Loudness & Safety Targets:
- Short SFX: -12.0 LUFS target (ITU-R BS.1770 K-weighted), peak <= 0.85
- Ambient BGM loops: -16.0 LUFS target, peak <= 0.80, exact integer-period
  16.000s circularly-wrapped loop for click-free seamless looping.
"""

from __future__ import annotations

import math
import os
from pathlib import Path
import struct
import wave

SAMPLE_RATE = 44100
TWO_PI = 2.0 * math.pi
MAX_PEAK = 0.85


# ---------------------------------------------------------------------------
# Deterministic lightweight PRNG (xorshift32) for subtle woody transients
# ---------------------------------------------------------------------------
class DeterministicNoise:
    def __init__(self, seed: int) -> None:
        self.state = seed & 0xFFFFFFFF
        if self.state == 0:
            self.state = 0xA3C59AC3

    def next_float(self) -> float:
        x = self.state
        x ^= (x << 13) & 0xFFFFFFFF
        x ^= (x >> 17) & 0xFFFFFFFF
        x ^= (x << 5) & 0xFFFFFFFF
        self.state = x
        return (x / 2147483647.5) - 1.0


# ---------------------------------------------------------------------------
# Biquad filter & ITU-R BS.1770-4 K-weighting loudness estimator
# ---------------------------------------------------------------------------
def _apply_biquad(
    samples: list[float],
    b0: float,
    b1: float,
    b2: float,
    a1: float,
    a2: float,
) -> list[float]:
    out = [0.0] * len(samples)
    z1 = 0.0
    z2 = 0.0
    for i, x in enumerate(samples):
        y = b0 * x + z1
        z1 = b1 * x - a1 * y + z2
        z2 = b2 * x - a2 * y
        out[i] = y
    return out


def _k_weight_coeffs(fs: float = SAMPLE_RATE) -> tuple[tuple[float, ...], tuple[float, ...]]:
    # Stage 1: High-shelf pre-filter (+4 dB above ~1682 Hz)
    f0 = 1681.974450955533
    g_db = 3.999843853973347
    q = 0.7071752369554196
    k = math.tan(math.pi * f0 / fs)
    vh = 10.0 ** (g_db / 20.0)
    vb = vh ** 0.4996667741545416
    a0 = 1.0 + k / q + k * k
    s1 = (
        (vh + vb * k / q + k * k) / a0,
        2.0 * (k * k - vh) / a0,
        (vh - vb * k / q + k * k) / a0,
        2.0 * (k * k - 1.0) / a0,
        (1.0 - k / q + k * k) / a0,
    )

    # Stage 2: RLB high-pass (~38 Hz)
    f1 = 38.13547087602444
    q1 = 0.5003270373238773
    k1 = math.tan(math.pi * f1 / fs)
    a0_hp = 1.0 + k1 / q1 + k1 * k1
    s2 = (
        1.0 / a0_hp,
        -2.0 / a0_hp,
        1.0 / a0_hp,
        2.0 * (k1 * k1 - 1.0) / a0_hp,
        (1.0 - k1 / q1 + k1 * k1) / a0_hp,
    )
    return s1, s2


_K_S1, _K_S2 = _k_weight_coeffs(SAMPLE_RATE)


def measure_lufs(samples: list[float]) -> float:
    if not samples:
        return -120.0
    y1 = _apply_biquad(samples, *_K_S1)
    y2 = _apply_biquad(y1, *_K_S2)
    mean_sq = sum(v * v for v in y2) / len(y2)
    return -0.691 + 10.0 * math.log10(mean_sq + 1e-12)


def _soft_limit(x: float, ceiling: float) -> float:
    """Gentle soft-knee ceiling limiter above 85% of ceiling."""
    knee = ceiling * 0.85
    ax = abs(x)
    if ax <= knee:
        return x
    excess = (ax - knee) / (ceiling - knee)
    limited = knee + (ceiling - knee) * math.tanh(excess)
    return limited if x >= 0.0 else -limited


def normalize_audio(
    samples: list[float],
    target_lufs: float,
    max_peak: float = MAX_PEAK,
    apply_edge_fade: bool = True,
) -> list[float]:
    if not samples:
        return samples
    # Remove DC offset
    mean_val = sum(samples) / len(samples)
    buf = [s - mean_val for s in samples]

    # Gain to target LUFS
    current_lufs = measure_lufs(buf)
    gain = 10.0 ** ((target_lufs - current_lufs) / 20.0)
    # Prevent extreme amplification of near-silent buffers
    gain = min(gain, 25.0)
    buf = [s * gain for s in buf]

    # Soft-limit peaks exceeding max_peak, then hard-cap for safety
    peak = max((abs(s) for s in buf), default=0.0)
    if peak > max_peak:
        buf = [_soft_limit(s, max_peak) for s in buf]
        peak2 = max((abs(s) for s in buf), default=0.0)
        if peak2 > max_peak:
            scale = max_peak / peak2
            buf = [s * scale for s in buf]

    if apply_edge_fade and len(buf) >= 128:
        fade_in = min(int(0.002 * SAMPLE_RATE), len(buf) // 10)
        fade_out = min(int(0.008 * SAMPLE_RATE), len(buf) // 5)
        for i in range(fade_in):
            buf[i] *= 0.5 * (1.0 - math.cos(math.pi * i / fade_in))
        for i in range(fade_out):
            idx = len(buf) - 1 - i
            buf[idx] *= 0.5 * (1.0 - math.cos(math.pi * i / fade_out))

    return buf


# ---------------------------------------------------------------------------
# Musical & wooden/marimba synthesis primitives
# ---------------------------------------------------------------------------
def midi_to_hz(midi: float) -> float:
    return 440.0 * (2.0 ** ((midi - 69.0) / 12.0))


def quantize_loop_freq(hz: float, loop_seconds: float) -> float:
    """Quantize frequency to an exact integer number of cycles per loop."""
    cycles = max(1, round(hz * loop_seconds))
    return cycles / loop_seconds


def add_marimba_note(
    buf: list[float],
    start_sec: float,
    freq: float,
    amp: float,
    decay_sec: float,
    brightness: float = 0.28,
    mallet_click: float = 0.12,
    circular: bool = False,
    noise_seed: int = 101,
) -> None:
    """Synthesize a warm rosewood marimba tone (fundamental + 4th + soft 2nd/3rd)."""
    n_total = len(buf)
    start_idx = int(round(start_sec * SAMPLE_RATE))
    dur_samples = int(min(decay_sec * 5.2, 3.0) * SAMPLE_RATE)
    attack_samples = max(1, int(0.0025 * SAMPLE_RATE))
    rng = DeterministicNoise(noise_seed)
    lp_noise = 0.0

    # Marimba acoustics: strong fundamental, characteristic 4th harmonic (2 octaves)
    # with faster decay, plus gentle warm 2nd and 3rd partials.
    f1 = freq
    f2 = freq * 2.0
    f3 = freq * 3.0
    f4 = freq * 4.002  # subtle natural bar tuning shimmer

    for k in range(dur_samples):
        idx = start_idx + k
        if circular:
            idx %= n_total
        elif idx < 0 or idx >= n_total:
            continue

        t = k / SAMPLE_RATE
        env_attack = 1.0 if k >= attack_samples else (k / attack_samples)
        env1 = env_attack * math.exp(-t / decay_sec)
        env2 = env_attack * math.exp(-t / (decay_sec * 0.42))
        env4 = env_attack * math.exp(-t / (decay_sec * 0.22))

        val = (
            1.00 * env1 * math.sin(TWO_PI * f1 * t)
            + 0.14 * brightness * env2 * math.sin(TWO_PI * f2 * t)
            + 0.08 * brightness * env4 * math.sin(TWO_PI * f3 * t)
            + 0.34 * brightness * env4 * math.sin(TWO_PI * f4 * t)
        )

        # Brief soft wooden mallet knock in first 10ms
        if mallet_click > 0.0 and t < 0.012:
            raw = rng.next_float()
            lp_noise = 0.62 * lp_noise + 0.38 * raw
            click_env = math.exp(-t / 0.0022)
            knock_tone = math.sin(TWO_PI * (freq * 2.6 + 600.0 * math.exp(-t / 0.003)) * t)
            val += mallet_click * click_env * (0.55 * lp_noise + 0.45 * knock_tone)

        buf[idx] += amp * val


def add_bell_shimmer(
    buf: list[float],
    start_sec: float,
    freq: float,
    amp: float,
    decay_sec: float,
    circular: bool = False,
) -> None:
    """Airy, crystalline celesta/bell overtone layer for combos & fanfares."""
    n_total = len(buf)
    start_idx = int(round(start_sec * SAMPLE_RATE))
    dur_samples = int(min(decay_sec * 5.0, 2.5) * SAMPLE_RATE)
    attack_samples = max(1, int(0.004 * SAMPLE_RATE))

    for k in range(dur_samples):
        idx = start_idx + k
        if circular:
            idx %= n_total
        elif idx < 0 or idx >= n_total:
            continue
        t = k / SAMPLE_RATE
        env_a = 1.0 if k >= attack_samples else (k / attack_samples)
        e1 = env_a * math.exp(-t / decay_sec)
        e2 = env_a * math.exp(-t / (decay_sec * 0.55))
        e3 = env_a * math.exp(-t / (decay_sec * 0.32))
        val = (
            0.70 * e1 * math.sin(TWO_PI * freq * t)
            + 0.28 * e2 * math.sin(TWO_PI * freq * 2.0 * t)
            + 0.14 * e3 * math.sin(TWO_PI * freq * 3.0 * t)
        )
        buf[idx] += amp * val


# ---------------------------------------------------------------------------
# SFX generators (11 files)
# ---------------------------------------------------------------------------
def gen_pick() -> list[float]:
    """~70ms soft high wooden tick when lifting a block."""
    n = int(0.070 * SAMPLE_RATE)
    buf = [0.0] * n
    rng = DeterministicNoise(11)
    lp = 0.0
    phase = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        # Crisp upward-to-settled woody tick
        f = 840.0 + 360.0 * math.exp(-t / 0.008)
        phase += TWO_PI * f / SAMPLE_RATE
        env = math.exp(-t / 0.015) * (1.0 - math.exp(-t / 0.0012))
        body = math.sin(phase) + 0.35 * math.sin(2.0 * phase) * math.exp(-t / 0.008)
        raw = rng.next_float()
        lp = 0.55 * lp + 0.45 * raw
        transient = 0.25 * lp * math.exp(-t / 0.0025)
        buf[i] = env * body + transient
    return normalize_audio(buf, target_lufs=-12.0, max_peak=0.82)


def gen_snap() -> list[float]:
    """~90ms warm tactile wooden 'thock' when snapping a block onto the board."""
    n = int(0.090 * SAMPLE_RATE)
    buf = [0.0] * n
    rng = DeterministicNoise(23)
    lp = 0.0
    phase_body = 0.0
    phase_wood = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        # Resonant woody body pitch drop (290 Hz -> 148 Hz)
        f_body = 148.0 + 142.0 * math.exp(-t / 0.011)
        f_wood = 560.0 + 240.0 * math.exp(-t / 0.006)
        phase_body += TWO_PI * f_body / SAMPLE_RATE
        phase_wood += TWO_PI * f_wood / SAMPLE_RATE

        env_attack = 1.0 - math.exp(-t / 0.0012)
        env_body = env_attack * math.exp(-t / 0.024)
        env_wood = env_attack * math.exp(-t / 0.012)

        raw = rng.next_float()
        lp = 0.68 * lp + 0.32 * raw
        click = 0.28 * lp * math.exp(-t / 0.003)

        buf[i] = (
            0.95 * env_body * math.sin(phase_body)
            + 0.38 * env_wood * math.sin(phase_wood)
            + 0.16 * env_wood * math.sin(2.0 * phase_wood)
            + click
        )
    return normalize_audio(buf, target_lufs=-12.0, max_peak=0.84)


def gen_invalid() -> list[float]:
    """~140ms gentle low muted wooden buzz (never harsh or jarring)."""
    n = int(0.140 * SAMPLE_RATE)
    buf = [0.0] * n
    for i in range(n):
        t = i / SAMPLE_RATE
        # Two soft muted pulses (double-thud feel) with gentle low beating
        pulse1 = math.exp(-((t - 0.024) / 0.020) ** 2)
        pulse2 = 0.78 * math.exp(-((t - 0.078) / 0.026) ** 2)
        env = min(1.0, (pulse1 + pulse2)) * (1.0 - math.exp(-t / 0.003))
        # Warm low muted tone: 162 Hz + 152 Hz gentle dissonance + soft 2nd harmonic
        tone = (
            0.60 * math.sin(TWO_PI * 162.0 * t)
            + 0.45 * math.sin(TWO_PI * 150.0 * t)
            + 0.18 * math.sin(TWO_PI * 324.0 * t)
        )
        buf[i] = env * tone
    return normalize_audio(buf, target_lufs=-12.5, max_peak=0.78)


def gen_clear_1() -> list[float]:
    """~180ms bright C5 + G5 marimba chime."""
    n = int(0.180 * SAMPLE_RATE)
    buf = [0.0] * n
    add_marimba_note(buf, 0.000, 523.251, 0.85, 0.068, brightness=0.42, mallet_click=0.14, noise_seed=31)
    add_marimba_note(buf, 0.014, 783.991, 0.78, 0.072, brightness=0.48, mallet_click=0.10, noise_seed=32)
    add_bell_shimmer(buf, 0.018, 1046.502, 0.20, 0.060)
    return normalize_audio(buf, target_lufs=-12.0, max_peak=0.84)


def gen_clear_2() -> list[float]:
    """~210ms rising D5 + A5 chime (+2 semitones)."""
    n = int(0.210 * SAMPLE_RATE)
    buf = [0.0] * n
    add_marimba_note(buf, 0.000, 587.330, 0.84, 0.078, brightness=0.46, mallet_click=0.14, noise_seed=41)
    add_marimba_note(buf, 0.016, 880.000, 0.82, 0.084, brightness=0.52, mallet_click=0.10, noise_seed=42)
    add_bell_shimmer(buf, 0.022, 1174.659, 0.24, 0.072)
    return normalize_audio(buf, target_lufs=-12.0, max_peak=0.84)


def gen_clear_3() -> list[float]:
    """~230ms rising E5 + B5 chime (+2 semitones)."""
    n = int(0.230 * SAMPLE_RATE)
    buf = [0.0] * n
    add_marimba_note(buf, 0.000, 659.255, 0.82, 0.084, brightness=0.50, mallet_click=0.13, noise_seed=51)
    add_marimba_note(buf, 0.016, 987.767, 0.84, 0.092, brightness=0.56, mallet_click=0.10, noise_seed=52)
    add_bell_shimmer(buf, 0.026, 1318.510, 0.28, 0.082)
    return normalize_audio(buf, target_lufs=-12.0, max_peak=0.84)


def gen_clear_4() -> list[float]:
    """~250ms rising G5 + D6 harmonic chord with warm low-mid anchor."""
    n = int(0.250 * SAMPLE_RATE)
    buf = [0.0] * n
    # Warm resonant anchor
    add_marimba_note(buf, 0.000, 391.995, 0.55, 0.090, brightness=0.30, mallet_click=0.12, noise_seed=61)
    # Bright harmonic stack G5 + B5 + D6 + sparkle G6
    add_marimba_note(buf, 0.006, 783.991, 0.78, 0.098, brightness=0.55, mallet_click=0.10, noise_seed=62)
    add_marimba_note(buf, 0.020, 987.767, 0.68, 0.100, brightness=0.55, mallet_click=0.08, noise_seed=63)
    add_marimba_note(buf, 0.032, 1174.659, 0.76, 0.105, brightness=0.60, mallet_click=0.08, noise_seed=64)
    add_bell_shimmer(buf, 0.036, 1567.982, 0.30, 0.092)
    return normalize_audio(buf, target_lufs=-12.0, max_peak=0.84)


def gen_combo_impact() -> list[float]:
    """~250ms warm tactile punch + luminous shimmer for Combo x3+."""
    n = int(0.250 * SAMPLE_RATE)
    buf = [0.0] * n
    # Warm sub-wooden punch
    phase = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        f_sub = 82.0 + 138.0 * math.exp(-t / 0.016)
        phase += TWO_PI * f_sub / SAMPLE_RATE
        env = (1.0 - math.exp(-t / 0.0015)) * math.exp(-t / 0.052)
        buf[i] += 0.82 * env * math.sin(phase)

    # Golden harmonic marimba + shimmer burst
    add_marimba_note(buf, 0.005, 523.251, 0.65, 0.095, brightness=0.50, mallet_click=0.14, noise_seed=71)
    add_marimba_note(buf, 0.020, 783.991, 0.62, 0.100, brightness=0.58, mallet_click=0.08, noise_seed=72)
    add_bell_shimmer(buf, 0.028, 1046.502, 0.34, 0.095)
    add_bell_shimmer(buf, 0.044, 1318.510, 0.28, 0.095)
    add_bell_shimmer(buf, 0.060, 1567.982, 0.24, 0.090)
    return normalize_audio(buf, target_lufs=-12.0, max_peak=0.84)


def gen_perfect_fanfare() -> list[float]:
    """~400ms bright C-major arpeggio fanfare for Perfect Clear."""
    n = int(0.400 * SAMPLE_RATE)
    buf = [0.0] * n
    # Warm chord root
    add_marimba_note(buf, 0.000, 261.626, 0.50, 0.175, brightness=0.25, mallet_click=0.10, noise_seed=81)
    # Bright rising major arpeggio: C5 -> E5 -> G5 -> C6 -> E6
    notes = [
        (0.000, 523.251, 0.72),
        (0.048, 659.255, 0.74),
        (0.096, 783.991, 0.78),
        (0.144, 1046.502, 0.85),
        (0.196, 1318.510, 0.76),
    ]
    for idx, (t0, hz, amp) in enumerate(notes):
        add_marimba_note(buf, t0, hz, amp, 0.135, brightness=0.56, mallet_click=0.11, noise_seed=82 + idx)
        add_bell_shimmer(buf, t0 + 0.008, hz * 2.0, amp * 0.24, 0.115)
    return normalize_audio(buf, target_lufs=-12.0, max_peak=0.84)


def gen_game_over() -> list[float]:
    """~290ms gentle descending wooden resolve (calm, never harsh/jumpscare)."""
    n = int(0.290 * SAMPLE_RATE)
    buf = [0.0] * n
    # Soft descending G4 -> E4 -> C4 warm marimba cadence
    notes = [
        (0.000, 391.995, 0.72, 0.105),
        (0.072, 329.628, 0.66, 0.110),
        (0.144, 261.626, 0.78, 0.130),
    ]
    for idx, (t0, hz, amp, dec) in enumerate(notes):
        add_marimba_note(buf, t0, hz, amp, dec, brightness=0.22, mallet_click=0.06, noise_seed=91 + idx)
    return normalize_audio(buf, target_lufs=-12.5, max_peak=0.80)


def gen_new_best() -> list[float]:
    """~420ms celebratory pentatonic sparkle arpeggio for New Best."""
    n = int(0.420 * SAMPLE_RATE)
    buf = [0.0] * n
    # C5 -> D5 -> E5 -> G5 -> A5 -> C6 -> G6 sparkling cascade
    notes = [
        (0.000, 523.251, 0.62),
        (0.042, 587.330, 0.64),
        (0.084, 659.255, 0.68),
        (0.126, 783.991, 0.72),
        (0.168, 880.000, 0.74),
        (0.210, 1046.502, 0.82),
        (0.258, 1567.982, 0.68),
    ]
    for idx, (t0, hz, amp) in enumerate(notes):
        add_marimba_note(buf, t0, hz, amp, 0.120, brightness=0.52, mallet_click=0.09, noise_seed=101 + idx)
        add_bell_shimmer(buf, t0 + 0.006, hz * 2.0 if hz < 1200 else hz, amp * 0.28, 0.110)
    return normalize_audio(buf, target_lufs=-12.0, max_peak=0.84)


# ---------------------------------------------------------------------------
# Seamless 16.0-second BGM loop generators (2 phase-aligned layers)
# ---------------------------------------------------------------------------
def _synthesize_bgm_core(intense: bool) -> list[float]:
    """Generate a seamless 16.000s (8 bars @ 120 BPM) C-major pentatonic loop.

    All continuous pad frequencies are quantized to exact integer cycles per
    16.0s and all percussive/marimba tails wrap circularly modulo buffer length,
    guaranteeing zero click at the loop boundary.
    """
    loop_sec = 16.0
    n = int(round(loop_sec * SAMPLE_RATE))  # 705,600 samples exact
    buf = [0.0] * n

    # 4 harmonic chords, 4.0 seconds each (2 bars of 4/4 @ 120 BPM)
    # Cmaj9(no7) -> Am7(pent) -> Dm7(pent) -> G6(pent) — warm, uplifting C-pentatonic
    chords = [
        # (root_hz, fifth_hz, upper_hz)
        (midi_to_hz(48), midi_to_hz(55), midi_to_hz(64)),  # C3, G3, E4
        (midi_to_hz(45), midi_to_hz(52), midi_to_hz(60)),  # A2, E3, C4
        (midi_to_hz(50), midi_to_hz(57), midi_to_hz(64)),  # D3, A3, E4
        (midi_to_hz(43), midi_to_hz(50), midi_to_hz(59)),  # G2, D3, B3 (warm lift back to C)
    ]

    # Pre-quantize chord pad frequencies to exact integer cycles in 16s
    q_chords = [
        tuple(quantize_loop_freq(f, loop_sec) for f in chord)
        for chord in chords
    ]
    # Continuous subtle root drone (C3 + G3) for lush harmonic glue
    f_drone_c = quantize_loop_freq(midi_to_hz(48), loop_sec)
    f_drone_g = quantize_loop_freq(midi_to_hz(55), loop_sec)
    f_lfo_slow = 2.0 / loop_sec   # 2 full breathing cycles per 16s
    f_lfo_shimmer = 16.0 / loop_sec  # 1 Hz gentle shimmer pulse in intense layer

    # Render warm breathing pad across all samples
    for i in range(n):
        t = i / SAMPLE_RATE
        # Smooth cyclic chord blending (4 segments of 4.0s with 0.8s cosine crossfade)
        pos = t / 4.0
        seg = int(pos) % 4
        frac = pos - math.floor(pos)
        next_seg = (seg + 1) % 4

        fade_w = 0.0
        if frac > 0.80:
            u = (frac - 0.80) / 0.20
            fade_w = 0.5 * (1.0 - math.cos(math.pi * u))

        c_now = q_chords[seg]
        c_nxt = q_chords[next_seg]

        pad_now = (
            0.46 * math.sin(TWO_PI * c_now[0] * t)
            + 0.30 * math.sin(TWO_PI * c_now[1] * t)
            + 0.20 * math.sin(TWO_PI * c_now[2] * t)
        )
        pad_nxt = (
            0.46 * math.sin(TWO_PI * c_nxt[0] * t)
            + 0.30 * math.sin(TWO_PI * c_nxt[1] * t)
            + 0.20 * math.sin(TWO_PI * c_nxt[2] * t)
        )
        pad = (1.0 - fade_w) * pad_now + fade_w * pad_nxt

        breath = 0.82 + 0.18 * math.sin(TWO_PI * f_lfo_slow * t)
        drone = 0.14 * math.sin(TWO_PI * f_drone_c * t) + 0.08 * math.sin(TWO_PI * f_drone_g * t)
        sample = 0.26 * breath * pad + drone

        if intense:
            # Extra airy harmonic shimmer pad (C5, G5, D6) with gentle rhythmic swell
            f_sh1 = quantize_loop_freq(midi_to_hz(72), loop_sec)
            f_sh2 = quantize_loop_freq(midi_to_hz(79), loop_sec)
            f_sh3 = quantize_loop_freq(midi_to_hz(86), loop_sec)
            shimmer_env = 0.65 + 0.35 * math.sin(TWO_PI * f_lfo_shimmer * t)
            shimmer = (
                0.45 * math.sin(TWO_PI * f_sh1 * t)
                + 0.35 * math.sin(TWO_PI * f_sh2 * t)
                + 0.20 * math.sin(TWO_PI * f_sh3 * t)
            )
            sample += 0.14 * shimmer_env * shimmer

        buf[i] = sample

    # Gentle C-major pentatonic marimba arpeggio (32 half-second eighth-note steps)
    # 0 = rest; MIDI numbers in C-major pentatonic (C4=60, D4=62, E4=64, G4=67, A4=69, C5=72, D5=74, E5=76)
    base_melody = [
        # Bar 1-2 (C)
        60, 64, 67, 72, 67, 64, 69, 67,
        # Bar 3-4 (Am)
        60, 64, 69, 72, 69, 64, 67, 64,
        # Bar 5-6 (Dm)
        62, 64, 69, 74, 69, 67, 64, 62,
        # Bar 7-8 (G -> lift to C)
        62, 67, 72, 74, 72, 67, 64, 67,
    ]
    step_sec = 0.5  # 32 * 0.5s = 16.0s exact
    for step, midi in enumerate(base_melody):
        t0 = step * step_sec
        # Expressive gentle accent on bar downbeats & beat 3
        vel = 0.34 if (step % 4 == 0) else (0.26 if (step % 2 == 0) else 0.20)
        hz = quantize_loop_freq(midi_to_hz(midi), loop_sec)
        add_marimba_note(
            buf,
            start_sec=t0,
            freq=hz,
            amp=vel,
            decay_sec=0.34,
            brightness=0.30 if not intense else 0.38,
            mallet_click=0.06,
            circular=True,
            noise_seed=200 + step,
        )

    # Warm soft bass pulse on beats 1 and 3 of each 2-bar chord
    bass_roots = [48, 48, 45, 45, 50, 50, 43, 43]
    for bar_idx, root_midi in enumerate(bass_roots):
        t_bar = bar_idx * 2.0
        hz = quantize_loop_freq(midi_to_hz(root_midi), loop_sec)
        add_marimba_note(
            buf,
            start_sec=t_bar,
            freq=hz,
            amp=0.26,
            decay_sec=0.55,
            brightness=0.14,
            mallet_click=0.03,
            circular=True,
            noise_seed=300 + bar_idx,
        )

    if intense:
        # Upbeat syncopated upper-register kalimba/bell counter-melody (64 quarter-beat steps = 0.25s)
        shimmer_pattern = [
            72, 0, 76, 0, 79, 0, 76, 74,
            72, 0, 79, 0, 81, 0, 79, 76,
            72, 0, 76, 0, 81, 0, 76, 72,
            74, 0, 76, 0, 79, 0, 76, 72,
            74, 0, 76, 0, 81, 0, 86, 81,
            79, 0, 76, 0, 74, 0, 76, 79,
            74, 0, 79, 0, 84, 0, 81, 79,
            76, 0, 79, 0, 84, 0, 79, 76,
        ]
        for idx, midi in enumerate(shimmer_pattern):
            if midi == 0:
                continue
            t0 = idx * 0.25
            hz = quantize_loop_freq(midi_to_hz(midi), loop_sec)
            add_bell_shimmer(
                buf,
                start_sec=t0,
                freq=hz,
                amp=0.14 if (idx % 4 == 0) else 0.10,
                decay_sec=0.20,
                circular=True,
            )

        # Subtle warm wooden pulse on off-beats (gentle rhythmic momentum, never harsh)
        rng = DeterministicNoise(999)
        for beat in range(32):
            if beat % 2 == 1:
                t_hit = beat * 0.5
                hit_start = int(round(t_hit * SAMPLE_RATE))
                lp = 0.0
                for k in range(int(0.028 * SAMPLE_RATE)):
                    t_local = k / SAMPLE_RATE
                    lp = 0.65 * lp + 0.35 * rng.next_float()
                    env = math.exp(-t_local / 0.005)
                    wood = math.sin(TWO_PI * 1120.0 * t_local)
                    buf[(hit_start + k) % n] += 0.055 * env * (0.55 * wood + 0.45 * lp)

    return normalize_audio(buf, target_lufs=-16.0, max_peak=0.78, apply_edge_fade=False)


# ---------------------------------------------------------------------------
# WAV writer & CLI entry point
# ---------------------------------------------------------------------------
def write_wav_16bit_mono(path: Path, samples: list[float]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    # Scale to int16 [-32767, 32767] with strict clamp
    pcm = bytearray(len(samples) * 2)
    pack_into = struct.pack_into
    for i, s in enumerate(samples):
        if s > 1.0:
            s = 1.0
        elif s < -1.0:
            s = -1.0
        val = int(round(s * 32767.0))
        if val > 32767:
            val = 32767
        elif val < -32767:
            val = -32767
        pack_into("<h", pcm, i * 2, val)

    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SAMPLE_RATE)
        wf.writeframes(pcm)


def main() -> None:
    repo_root = Path(__file__).resolve().parent.parent
    out_dir = repo_root / "app" / "assets" / "audio"
    out_dir.mkdir(parents=True, exist_ok=True)

    keep_file = out_dir / ".keep"
    if keep_file.exists():
        keep_file.unlink()

    specs = [
        ("pick.wav", gen_pick, False),
        ("snap.wav", gen_snap, False),
        ("invalid.wav", gen_invalid, False),
        ("clear_1.wav", gen_clear_1, False),
        ("clear_2.wav", gen_clear_2, False),
        ("clear_3.wav", gen_clear_3, False),
        ("clear_4.wav", gen_clear_4, False),
        ("combo_impact.wav", gen_combo_impact, False),
        ("perfect_fanfare.wav", gen_perfect_fanfare, False),
        ("game_over.wav", gen_game_over, False),
        ("new_best.wav", gen_new_best, False),
        ("bgm_base.wav", lambda: _synthesize_bgm_core(intense=False), True),
        ("bgm_intense.wav", lambda: _synthesize_bgm_core(intense=True), True),
    ]

    print(f"Generating {len(specs)} KuboSnap audio assets in {out_dir} ...")
    print(f"{'File':<22} {'Dur(ms)':>8} {'Peak':>7} {'LUFS':>8} {'SeamΔ':>8} {'Bytes':>10}")
    print("-" * 70)

    for filename, fn, is_loop in specs:
        samples = fn()
        target = out_dir / filename
        write_wav_16bit_mono(target, samples)

        dur_ms = len(samples) * 1000.0 / SAMPLE_RATE
        peak = max((abs(s) for s in samples), default=0.0)
        lufs = measure_lufs(samples)
        seam_delta = abs(samples[-1] - samples[0]) if is_loop else 0.0
        size_bytes = target.stat().st_size

        assert peak <= MAX_PEAK + 1e-4, f"{filename} exceeded peak limit: {peak}"
        assert size_bytes > 44, f"{filename} unexpectedly empty"

        seam_str = f"{seam_delta:.5f}" if is_loop else "  n/a"
        print(
            f"{filename:<22} {dur_ms:8.1f} {peak:7.4f} {lufs:8.2f} {seam_str:>8} {size_bytes:10d}"
        )


if __name__ == "__main__":
    main()
