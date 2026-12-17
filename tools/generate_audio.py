#!/usr/bin/env python3
"""KROVOVI — original audio generator.

Synthesises every sound effect and the ambient dusk theme from scratch with
numpy. No samples, loops or third-party recordings are used. Output:

    assets/audio/sfx/*.wav   (16-bit PCM, 44.1 kHz)
    assets/audio/music/dusk_theme.ogg

Usage:  python3 tools/generate_audio.py
Requires: numpy, ffmpeg (for OGG encoding only).
"""
from __future__ import annotations

import math
import os
import subprocess
import tempfile
import wave

import numpy as np

SR = 44100
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SFX_DIR = os.path.join(ROOT, "assets", "audio", "sfx")
MUSIC_DIR = os.path.join(ROOT, "assets", "audio", "music")
RNG = np.random.default_rng(20261217)


# ----------------------------------------------------------------------------
# Helpers
# ----------------------------------------------------------------------------
def t_axis(duration: float) -> np.ndarray:
    return np.arange(int(round(duration * SR)), dtype=np.float64) / SR


def sine(freq, t):
    return np.sin(2.0 * np.pi * np.asarray(freq) * t)


def exp_env(t, decay, attack=0.003):
    env = np.exp(-t * decay)
    if attack > 0:
        env = env * np.clip(t / attack, 0.0, 1.0)
    return env


def sweep(f0, f1, t, tau=None):
    """Exponential frequency sweep from f0 to f1 over the length of t."""
    tau = tau if tau is not None else t[-1] + 1e-9
    k = np.clip(t / tau, 0.0, 1.0)
    f = f0 * (f1 / f0) ** k
    return np.cumsum(f) / SR


def noise(n: int) -> np.ndarray:
    return RNG.standard_normal(n)


def lowpass(x: np.ndarray, cutoff: float, passes: int = 2) -> np.ndarray:
    """Simple one-pole low-pass (cascade for a steeper slope)."""
    a = math.exp(-2.0 * math.pi * cutoff / SR)
    y = x.astype(np.float64).copy()
    for _ in range(passes):
        z = 0.0
        out = np.empty_like(y)
        for i in range(len(y)):
            z = (1.0 - a) * y[i] + a * z
            out[i] = z
        y = out
    return y


def highpass(x: np.ndarray, cutoff: float, passes: int = 1) -> np.ndarray:
    return x - lowpass(x, cutoff, passes)


def fade_edges(x: np.ndarray, fade_in: float = 0.002, fade_out: float = 0.01) -> np.ndarray:
    n = len(x)
    a = min(int(fade_in * SR), n // 2)
    b = min(int(fade_out * SR), n // 2)
    y = x.copy()
    if a > 0:
        y[:a] *= np.linspace(0.0, 1.0, a)
    if b > 0:
        y[-b:] *= np.linspace(1.0, 0.0, b)
    return y


def normalize(x: np.ndarray, peak: float = 0.85) -> np.ndarray:
    m = float(np.max(np.abs(x))) if len(x) else 0.0
    if m < 1e-9:
        return x
    return x * (peak / m)


def mix_at(dst: np.ndarray, src: np.ndarray, start: float = 0.0, gain: float = 1.0) -> None:
    i0 = int(round(start * SR))
    if i0 >= len(dst):
        return
    n = min(len(src), len(dst) - i0)
    dst[i0:i0 + n] += src[:n] * gain


def write_wav(path: str, data: np.ndarray) -> None:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    clipped = np.clip(data, -1.0, 1.0)
    pcm = (clipped * 32767.0).astype(np.int16)
    if pcm.ndim == 1:
        pcm = pcm.reshape(-1, 1)
    with wave.open(path, "wb") as w:
        w.setnchannels(pcm.shape[1])
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())
    print("  wrote", os.path.relpath(path, ROOT), f"({len(data) / SR:.2f}s)")


def note_hz(name: str) -> float:
    names = {"C": 0, "C#": 1, "D": 2, "D#": 3, "E": 4, "F": 5, "F#": 6, "G": 7, "G#": 8, "A": 9, "A#": 10, "B": 11}
    pitch = name[:-1]
    octave = int(name[-1])
    midi = 12 * (octave + 1) + names[pitch]
    return 440.0 * 2.0 ** ((midi - 69) / 12.0)


def midi_hz(m: float) -> float:
    return 440.0 * 2.0 ** ((m - 69) / 12.0)


def bell(freq: float, t: np.ndarray, decay: float = 5.5, bright: float = 0.35) -> np.ndarray:
    """Warm kalimba / music-box voice."""
    atk = np.clip(t / 0.004, 0.0, 1.0)
    fundamental = np.sin(2 * np.pi * freq * t) * np.exp(-t * decay)
    second = bright * np.sin(2 * np.pi * freq * 2.0 * t + 0.3) * np.exp(-t * decay * 1.9)
    third = bright * 0.4 * np.sin(2 * np.pi * freq * 3.01 * t) * np.exp(-t * decay * 3.4)
    return (fundamental + second + third) * atk


# ----------------------------------------------------------------------------
# Sound effects
# ----------------------------------------------------------------------------
def make_charge_loop() -> np.ndarray:
    """Seamless 1.0 s loopable hum that rises in pitch while held."""
    dur = 1.0
    t = t_axis(dur)
    f0 = 110.0
    sig = (
        0.55 * sine(f0, t)
        + 0.26 * sine(2 * f0, t + 0.004)
        + 0.10 * sine(3 * f0, t)
        + 0.05 * sine(4 * f0, t)
    )
    sig *= 1.0 + 0.07 * sine(5.0, t) + 0.03 * sine(11.0, t)
    # tiny periodic air to make it breathe
    air = lowpass(noise(len(t)), 1800, 1)
    air = air - np.mean(air)
    # Make the noise loop seamless by crossfading its ends.
    xf = int(0.08 * SR)
    ramp = np.linspace(0, 1, xf)
    air[:xf] = air[:xf] * ramp + air[-xf:] * (1 - ramp)
    air = air[:-xf]
    # Rebuild to exact length with the periodic part.
    sig_full = sig[: len(air)] + 0.05 * air
    period = len(air)
    # Extend to exactly SR samples by wrapping the periodic signal.
    idx = np.arange(int(SR)) % period
    out = sig_full[idx]
    return normalize(out, 0.5)


def make_takeoff() -> np.ndarray:
    dur = 0.34
    t = t_axis(dur)
    out = np.zeros_like(t)
    # springy pluck rising
    ph = sweep(190.0, 520.0, t, 0.22)
    pluck = np.sin(2 * np.pi * ph) * exp_env(t, 11.0, 0.004)
    # a touch of second harmonic
    pluck += 0.25 * np.sin(4 * np.pi * ph) * exp_env(t, 20.0, 0.004)
    out += 0.55 * pluck
    # whoosh
    n = noise(len(t))
    whoosh = highpass(n, 1400, 1) * np.sin(np.clip(t / dur, 0, 1) * np.pi) ** 1.4
    out += 0.16 * whoosh
    return normalize(fade_edges(out, 0.002, 0.03), 0.8)


def make_air_loop() -> np.ndarray:
    dur = 0.9
    n = int(dur * SR)
    x = noise(n)
    w = lowpass(x, 900, 2)
    base = n // 4  # 0.225 s
    # periodic amplitude modulation
    t = np.arange(n) / SR
    mod = 1.0 + 0.25 * np.sin(2 * np.pi * t / dur * 2) + 0.12 * np.sin(2 * np.pi * t / dur * 5)
    y = w * mod
    # crossfade ends to make it loop seamlessly
    xf = int(0.12 * SR)
    ramp = np.linspace(0, 1, xf)
    y[:xf] = y[:xf] * ramp + y[-xf:] * (1 - ramp)
    y = y[:-xf]
    # fill back to n samples seamlessly
    reps = int(math.ceil(n / len(y)))
    y = np.tile(y, reps)[:n]
    return normalize(y, 0.5)


def make_landing() -> np.ndarray:
    dur = 0.3
    t = t_axis(dur)
    out = np.zeros_like(t)
    # soft low thump
    ph = sweep(135.0, 58.0, t, 0.12)
    thump = np.sin(2 * np.pi * ph) * exp_env(t, 24.0, 0.002)
    out += 0.95 * thump
    # terracotta tile "tok": short band-passed noise bursts
    for i, (start, amp, cut) in enumerate([(0.0, 0.34, 2100.0), (0.052, 0.16, 1500.0), (0.09, 0.07, 1100.0)]):
        n = noise(int(0.05 * SR))
        burst = lowpass(highpass(n, cut * 0.6, 1), cut * 1.5, 1)
        burst *= np.exp(-np.arange(len(n)) / SR * 120.0)
        mix_at(out, burst, start, amp)
    return normalize(fade_edges(out, 0.001, 0.04), 0.82)


def make_perfect() -> np.ndarray:
    dur = 1.15
    t = t_axis(dur)
    out = np.zeros_like(t)
    notes = [("D5", 0.00), ("F#5", 0.065), ("A5", 0.13), ("D6", 0.195)]
    for i, (name, start) in enumerate(notes):
        seg = bell(note_hz(name), t, decay=5.0, bright=0.4) * 0.42
        mix_at(out, seg, start)
    # airy sparkle on top
    sp = np.sin(2 * np.pi * note_hz("A6") * t) * exp_env(t, 9.0, 0.01) * 0.07
    mix_at(out, sp, 0.25)
    return normalize(fade_edges(out, 0.001, 0.12), 0.8)


def make_perfect_combo() -> np.ndarray:
    dur = 1.6
    t = t_axis(dur)
    out = np.zeros_like(t)
    # warm pad swell
    for name in ("D3", "A3", "D4", "F#4"):
        f = note_hz(name)
        pad = (np.sin(2 * np.pi * f * t) + 0.3 * np.sin(4 * np.pi * f * t)) * np.clip(t / 0.08, 0, 1) * np.exp(-t * 2.2)
        out += pad * 0.10
    run = [("D5", 0.00), ("F#5", 0.06), ("A5", 0.12), ("D6", 0.18), ("F#6", 0.24)]
    for name, start in run:
        mix_at(out, bell(note_hz(name), t, decay=4.2, bright=0.45) * 0.4, start)
    # shimmering high chord
    for name in ("D6", "A6", "D7"):
        seg = np.sin(2 * np.pi * note_hz(name) * t) * exp_env(t, 4.0, 0.05) * 0.055
        mix_at(out, seg, 0.3)
    return normalize(fade_edges(out, 0.001, 0.2), 0.85)


def make_teeter() -> np.ndarray:
    dur = 0.55
    t = t_axis(dur)
    vib = 1.0 + 0.55 * np.clip(t / dur, 0, 1)
    base = 320.0 + 90.0 * (t / dur) ** 1.5
    f = base + 26.0 * vib * np.sin(2 * np.pi * (13.0 + 6.0 * t) * t)
    ph = np.cumsum(f) / SR
    y = np.sin(2 * np.pi * ph) + 0.25 * np.sin(4 * np.pi * ph)
    env = np.sin(np.clip(t / dur, 0, 1) * np.pi) ** 0.8
    return normalize(fade_edges(y * env, 0.01, 0.03), 0.42)


def make_fall() -> np.ndarray:
    dur = 0.85
    t = t_axis(dur)
    k = np.clip(t / dur, 0, 1)
    f = 760.0 * (150.0 / 760.0) ** k + 18.0 * np.sin(2 * np.pi * 7.0 * t)
    ph = np.cumsum(f) / SR
    y = np.sin(2 * np.pi * ph) * 0.55 + 0.18 * np.sin(4 * np.pi * ph)
    env = np.clip(t / 0.03, 0, 1) * (1.0 - k) ** 0.6
    air = highpass(noise(len(t)), 1800, 1) * (1.0 - k) ** 1.5 * 0.08
    return normalize(fade_edges(y * env + air, 0.004, 0.08), 0.55)


def make_new_best() -> np.ndarray:
    dur = 1.9
    t = t_axis(dur)
    out = np.zeros_like(t)
    for name in ("D3", "A3", "D4", "F#4", "A4"):
        f = note_hz(name)
        pad = (np.sin(2 * np.pi * f * t) + 0.25 * np.sin(4 * np.pi * f * t)) * np.clip(t / 0.15, 0, 1) * np.exp(-t * 1.6)
        out += pad * 0.085
    fanfare = [("D5", 0.00), ("A5", 0.10), ("D6", 0.20), ("F#6", 0.32), ("A6", 0.46)]
    for name, start in fanfare:
        mix_at(out, bell(note_hz(name), t, decay=3.4, bright=0.45) * 0.4, start)
    return normalize(fade_edges(out, 0.001, 0.25), 0.85)


def make_complete() -> np.ndarray:
    dur = 3.0
    t = t_axis(dur)
    out = np.zeros_like(t)
    for name in ("D3", "A3", "D4", "F#4", "A4", "D5"):
        f = note_hz(name)
        pad = (np.sin(2 * np.pi * f * t) + 0.3 * np.sin(4 * np.pi * f * t)) * np.clip(t / 0.25, 0, 1) * np.exp(-t * 1.1)
        out += pad * 0.085
    run = [("D5", 0.00), ("F#5", 0.11), ("A5", 0.22), ("D6", 0.33), ("F#6", 0.46), ("A6", 0.60), ("D7", 0.76)]
    for name, start in run:
        mix_at(out, bell(note_hz(name), t, decay=2.8, bright=0.42) * 0.36, start)
    return normalize(fade_edges(out, 0.001, 0.35), 0.85)


def make_ui_click() -> np.ndarray:
    dur = 0.09
    t = t_axis(dur)
    y = np.sin(2 * np.pi * 880.0 * t) * exp_env(t, 70.0, 0.001) * 0.5
    n = highpass(noise(len(t)), 2500, 1) * exp_env(t, 160.0, 0.0005) * 0.25
    return normalize(fade_edges(y + n, 0.0005, 0.02), 0.4)


def make_ui_confirm() -> np.ndarray:
    dur = 0.3
    t = t_axis(dur)
    out = np.zeros_like(t)
    mix_at(out, bell(note_hz("D6"), t, decay=14.0, bright=0.3), 0.0, 0.5)
    mix_at(out, bell(note_hz("A6"), t, decay=11.0, bright=0.3), 0.07, 0.45)
    return normalize(fade_edges(out, 0.001, 0.05), 0.5)


# ----------------------------------------------------------------------------
# Ambient music: "Dusk Theme" — 16 bars at 72 BPM, seamless loop
# ----------------------------------------------------------------------------
def make_music() -> tuple[np.ndarray, int]:
    bpm = 72.0
    beat = 60.0 / bpm
    bars = 16
    beats = bars * 4
    total = int(round(beats * beat * SR))
    L = np.zeros(total)
    R = np.zeros(total)

    def add_wrap(buf_l, buf_r, seg_l, seg_r, start_sec, gain=1.0):
        i0 = int(round(start_sec * SR)) % total
        n = len(seg_l)
        idx = (i0 + np.arange(n)) % total
        np.add.at(buf_l, idx, seg_l * gain)
        np.add.at(buf_r, idx, seg_r * gain)

    # --- Chord pads (2 bars each) -------------------------------------------
    chords = [
        ("Bm9", ["B1", "F#2", "B2", "D3", "A3", "C#4"]),
        ("Gmaj7", ["G1", "D2", "G2", "B2", "F#3", "A3"]),
        ("Dmaj9", ["D2", "A2", "D3", "F#3", "A3", "C#4"]),
        ("A69", ["A1", "E2", "A2", "C#3", "F#3", "B3"]),
        ("Bm9", ["B1", "F#2", "B2", "D3", "A3", "C#4"]),
        ("Gmaj9", ["G1", "D2", "G2", "B2", "D3", "A3"]),
        ("Em9", ["E2", "B2", "E3", "G3", "D4", "F#4"]),
        ("A7sus", ["A1", "E2", "A2", "D3", "G3", "B3"]),
    ]
    chord_len = 8.0 * beat
    pad_attack = 1.4
    pad_release = 2.6
    for ci, (name, notes) in enumerate(chords):
        start = ci * chord_len
        pad_dur = chord_len + pad_release - 0.6
        tt = t_axis(pad_dur)
        env = np.clip(tt / pad_attack, 0, 1) ** 1.5 * np.clip((pad_dur - tt) / pad_release, 0, 1) ** 1.4
        seg_l = np.zeros_like(tt)
        seg_r = np.zeros_like(tt)
        for ni, note in enumerate(notes):
            f = note_hz(note)
            detune = 0.0016
            # gentle chorus: left and right use opposite detune + slow LFO
            lfo_l = 1.0 + 0.12 * np.sin(2 * np.pi * (0.11 + 0.017 * ni) * tt + ni)
            lfo_r = 1.0 + 0.12 * np.sin(2 * np.pi * (0.13 + 0.013 * ni) * tt + ni * 1.7)
            fl = f * (1.0 - detune)
            fr = f * (1.0 + detune)
            voice_l = np.sin(2 * np.pi * fl * tt) + 0.22 * np.sin(4 * np.pi * fl * tt + 0.4) + 0.06 * np.sin(6 * np.pi * fl * tt)
            voice_r = np.sin(2 * np.pi * fr * tt + 0.6) + 0.22 * np.sin(4 * np.pi * fr * tt + 0.9) + 0.06 * np.sin(6 * np.pi * fr * tt)
            w = 0.115 if ni < 2 else 0.085
            seg_l += voice_l * lfo_l * w
            seg_r += voice_r * lfo_r * w
        # soft low-pass on the pads by adding a smoothed copy? keep the warm sines
        add_wrap(L, R, seg_l * env, seg_r * env, start)

    # --- Soft bass ------------------------------------------------------------
    bass_roots = ["B1", "G1", "D2", "A1", "B1", "G1", "E2", "A1"]
    for ci, root in enumerate(bass_roots):
        f = note_hz(root)
        for half in (0, 4):
            start = ci * chord_len + half * beat
            drum_dur = 3.6 * beat
            tt = t_axis(drum_dur)
            env = np.clip(tt / 0.06, 0, 1) * np.exp(-tt * 1.1) * np.clip((drum_dur - tt) / 0.25, 0, 1)
            y = (np.sin(2 * np.pi * f * tt) + 0.25 * np.sin(4 * np.pi * f * tt)) * env * 0.20
            add_wrap(L, R, y, y, start)

    # --- Kalimba melody -------------------------------------------------------
    # (beat position, note name) — hand composed, sparse and unhurried.
    melody = [
        # phrase 1 (Bm9)
        (0.50, "F#5"), (1.50, "A5"), (2.00, "B5"), (3.25, "A5"), (3.75, "F#5"), (5.00, "E5"), (5.75, "F#5"), (7.00, "D5"),
        # phrase 2 (Gmaj7)
        (8.50, "D5"), (9.50, "F#5"), (10.25, "B5"), (11.50, "A5"), (12.50, "F#5"), (13.75, "G5"), (15.00, "F#5"),
        # phrase 3 (Dmaj9)
        (16.50, "F#5"), (17.50, "A5"), (18.00, "D6"), (19.25, "C#6"), (20.00, "A5"), (21.50, "F#5"), (22.75, "E5"), (23.50, "D5"),
        # phrase 4 (A6/9)
        (24.50, "E5"), (25.25, "F#5"), (26.00, "A5"), (28.00, "C#6"), (29.25, "B5"), (30.50, "A5"), (31.75, "E5"),
        # phrase 5 (Bm9) — climbs higher
        (32.50, "D6"), (33.75, "B5"), (34.50, "A5"), (36.00, "F#5"), (37.25, "A5"), (38.50, "B5"),
        # phrase 6 (Gmaj9)
        (40.50, "B5"), (41.50, "D6"), (42.25, "B5"), (43.50, "A5"), (44.50, "F#5"), (46.00, "G5"), (47.25, "F#5"),
        # phrase 7 (Em9)
        (48.50, "E5"), (49.50, "G5"), (50.25, "B5"), (51.50, "A5"), (52.50, "G5"), (53.75, "F#5"), (55.00, "E5"),
        # phrase 8 (A7sus) — open ending that wraps into the top
        (56.50, "E5"), (57.50, "A5"), (58.25, "C#6"), (59.50, "E6"), (60.75, "C#6"), (62.00, "A5"), (63.25, "D5"),
    ]
    n_note = int(3.2 * SR)
    tn = np.arange(n_note) / SR
    for i, (b, name) in enumerate(melody):
        f = note_hz(name)
        y = bell(f, tn, decay=2.1, bright=0.32) * 0.34
        # a soft octave "glass" layer
        y += np.sin(2 * np.pi * f * 2.0 * tn) * np.exp(-tn * 5.0) * np.clip(tn / 0.01, 0, 1) * 0.035
        pan = 0.5 + 0.22 * math.sin(i * 1.7)
        add_wrap(L, R, y * (1 - pan) * 1.4, y * pan * 1.4, b * beat)

    # --- City air bed (seamlessly looped low noise) ---------------------------
    bed = lowpass(noise(total), 420, 1)
    bed = bed - np.mean(bed)
    # circular smoothing of the first/last second
    xf = int(0.5 * SR)
    ramp = np.linspace(0, 1, xf)
    bed[:xf] = bed[:xf] * ramp + bed[-xf:] * (1 - ramp)
    bed = highpass(bed, 40, 1)
    bed *= 0.035 / max(1e-9, np.max(np.abs(bed)))
    L += bed
    R += np.roll(bed, 311)

    stereo = np.stack([L, R], axis=1)
    peak = float(np.max(np.abs(stereo)))
    if peak > 0.72:
        stereo *= 0.72 / peak
    return stereo, total


def main() -> None:
    print("KROVOVI audio generator")
    os.makedirs(SFX_DIR, exist_ok=True)
    os.makedirs(MUSIC_DIR, exist_ok=True)
    sfx = {
        "charge_loop": make_charge_loop(),
        "takeoff": make_takeoff(),
        "air_loop": make_air_loop(),
        "landing": make_landing(),
        "perfect": make_perfect(),
        "perfect_combo": make_perfect_combo(),
        "teeter": make_teeter(),
        "fall": make_fall(),
        "new_best": make_new_best(),
        "complete": make_complete(),
        "ui_click": make_ui_click(),
        "ui_confirm": make_ui_confirm(),
    }
    for name, data in sfx.items():
        write_wav(os.path.join(SFX_DIR, name + ".wav"), data)

    stereo, _ = make_music()
    tmp = os.path.join(tempfile.gettempdir(), "krovovi_dusk_theme.wav")
    write_wav(tmp, stereo)
    ogg_path = os.path.join(MUSIC_DIR, "dusk_theme.ogg")
    subprocess.run(
        # ffmpeg's built-in Vorbis encoder (no external libvorbis required).
        ["ffmpeg", "-y", "-loglevel", "error", "-i", tmp, "-c:a", "vorbis", "-strict", "-2", "-ac", "2", "-ar", "44100", "-q:a", "5", ogg_path],
        check=True,
    )
    os.remove(tmp)
    print("  wrote", os.path.relpath(ogg_path, ROOT), f"({os.path.getsize(ogg_path) / 1024:.0f} KB)")
    print("Done.")


if __name__ == "__main__":
    main()
