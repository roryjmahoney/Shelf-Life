#!/usr/bin/env python3
"""
Synthesize cohesive, warm indie supermarket audio assets for Shelf Life:
  - assets/audio/music_loop.ogg      (cozy marimba + Rhodes chord progression loop)
  - assets/audio/ambience_store.ogg  (gentle warm supermarket room tone)
  - assets/audio/sfx_scan.wav        (bright checkout barcode scanner beep)
  - assets/audio/sfx_register.wav    (vintage cash register bell ding)
  - assets/audio/sfx_build.wav       (warm wooden construction thud + tap)
  - assets/audio/sfx_stock.wav       (soft shelf placement pop)
  - assets/audio/sfx_chime.wav       (supermarket PA ding-dong chime)
  - assets/audio/sfx_ui_tap.wav      (tactile soft wooden button click)
  - assets/audio/sfx_achievement.wav (cheerful brass/marimba fanfare)
"""
import math
import os
import subprocess
import wave
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "audio")
SR = 22050


def save_wav(path, samples):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    pcm = np.clip(samples * 32767.0, -32767, 32767).astype(np.int16)
    with wave.open(path, "w") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(pcm.tobytes())


def wav_to_ogg(wav_path, ogg_path, bitrate="64k"):
    subprocess.run(
        ["ffmpeg", "-y", "-loglevel", "error", "-i", wav_path, "-c:a", "libvorbis", "-b:a", bitrate, ogg_path],
        check=True,
    )
    os.remove(wav_path)


def env_ad(n, attack_s, decay_s):
    t = np.arange(n) / SR
    a = np.clip(t / max(attack_s, 1e-4), 0.0, 1.0)
    d = np.exp(-np.maximum(0.0, t - attack_s) / max(decay_s, 1e-4))
    return a * d


def tone(freq, dur, amp=0.5, decay=0.15, harmonic=0.0):
    n = int(SR * dur)
    t = np.arange(n) / SR
    sig = np.sin(2 * math.pi * freq * t)
    if harmonic > 0:
        sig += harmonic * np.sin(4 * math.pi * freq * t)
        sig /= (1.0 + harmonic)
    return sig * env_ad(n, 0.005, decay) * amp


def gen_sfx():
    # Scanner beep
    save_wav(os.path.join(OUT, "sfx_scan.wav"), tone(1396.9, 0.09, 0.34, 0.06, 0.15))

    # Cash register bell ding + subtle drawer click
    n = int(SR * 0.65)
    t = np.arange(n) / SR
    bell = (np.sin(2 * math.pi * 1760 * t) * 0.55 +
            np.sin(2 * math.pi * 2637 * t) * 0.35 +
            np.sin(2 * math.pi * 3520 * t) * 0.2) * env_ad(n, 0.002, 0.22)
    click = tone(280, 0.05, 0.25, 0.015)
    buf = np.zeros(n)
    buf[:len(click)] += click
    buf += bell * 0.48
    save_wav(os.path.join(OUT, "sfx_register.wav"), buf)

    # Construction pop (wood thud + bright nail tap)
    thud = tone(150, 0.16, 0.5, 0.055, 0.25)
    tap = tone(420, 0.08, 0.22, 0.025)
    buf = np.zeros(int(SR * 0.22))
    buf[:len(thud)] += thud
    buf[int(SR * 0.04):int(SR * 0.04) + len(tap)] += tap
    save_wav(os.path.join(OUT, "sfx_build.wav"), buf)

    # Stock shelf soft pop
    n = int(SR * 0.12)
    t = np.arange(n) / SR
    freq = np.linspace(320, 560, n)
    sig = np.sin(2 * math.pi * np.cumsum(freq) / SR) * env_ad(n, 0.004, 0.04) * 0.32
    save_wav(os.path.join(OUT, "sfx_stock.wav"), sig)

    # Supermarket PA ding-dong chime (C5 -> G4)
    c5 = tone(523.25, 0.45, 0.35, 0.22, 0.12)
    g4 = tone(392.00, 0.65, 0.35, 0.32, 0.12)
    buf = np.zeros(int(SR * 1.05))
    buf[:len(c5)] += c5
    buf[int(SR * 0.32):int(SR * 0.32) + len(g4)] += g4
    save_wav(os.path.join(OUT, "sfx_chime.wav"), buf)

    # Tactile UI button click
    save_wav(os.path.join(OUT, "sfx_ui_tap.wav"), tone(640, 0.045, 0.22, 0.014, 0.1))

    # Achievement fanfare (F4 - A4 - C5 - F5 warm marimba arpeggio)
    notes = [349.23, 440.00, 523.25, 698.46]
    buf = np.zeros(int(SR * 0.95))
    for i, f in enumerate(notes):
        nt = tone(f, 0.55, 0.36, 0.22, 0.18)
        start = int(i * SR * 0.085)
        end = min(len(buf), start + len(nt))
        buf[start:end] += nt[:end - start]
    save_surf = buf * 0.85
    save_wav(os.path.join(OUT, "sfx_achievement.wav"), save_surf)


def gen_music_and_ambience():
    # Cozy 16-second loop in F Major (Fmaj7 - Dm7 - Gm7 - C9) with marimba melody
    bpm = 104.0
    beat = 60.0 / bpm
    total_beats = 28
    dur = total_beats * beat
    n = int(SR * dur)
    mix = np.zeros(n)

    chords = [
        [174.61, 220.00, 261.63, 329.63],  # Fmaj7
        [146.83, 174.61, 220.00, 261.63],  # Dm7
        [196.00, 233.08, 293.66, 349.23],  # Gm7
        [130.81, 196.00, 233.08, 293.66],  # C7/9
    ]
    # Warm electric-piano pads (one chord per 4 beats)
    for b_idx in range(0, total_beats, 4):
        ch = chords[(b_idx // 4) % len(chords)]
        start = int(b_idx * beat * SR)
        cdur = min(4.0 * beat, (n - start) / SR)
        cn = int(cdur * SR)
        t = np.arange(cn) / SR
        env = np.clip(t / 0.18, 0, 1) * np.clip((cdur - t) / 0.25, 0, 1)
        pad = np.zeros(cn)
        for f in ch:
            pad += np.sin(2 * math.pi * f * t) * 0.18
            pad += np.sin(4 * math.pi * f * t) * 0.04
        mix[start:start + cn] += pad * env * 0.28

    # Playful plucked marimba top pattern
    melody = [
        (0, 523.25), (1.5, 440.00), (2, 349.23), (3, 440.00),
        (4, 392.00), (5, 349.23), (6.5, 440.00), (7, 523.25),
        (8, 587.33), (9, 523.25), (10, 466.16), (11, 392.00),
        (12, 440.00), (13.5, 523.25), (14, 392.00), (15, 349.23),
        (16, 523.25), (17, 587.33), (18, 659.25), (19, 523.25),
        (20, 440.00), (21.5, 523.25), (22, 392.00), (24, 349.23),
        (25, 440.00), (26, 523.25),
    ]
    for b, f in melody:
        start = int(b * beat * SR)
        nt = tone(f, 0.42, 0.26, 0.12, 0.12)
        end = min(n, start + len(nt))
        mix[start:end] += nt[:end - start]

    # Gentle crossfade at loop seam
    fade = int(SR * 0.3)
    mix[:fade] *= np.linspace(0.0, 1.0, fade)
    mix[-fade:] *= np.linspace(1.0, 0.0, fade)

    tmp_music = os.path.join(OUT, "_music_tmp.wav")
    save_wav(tmp_music, mix * 0.72)
    wav_to_ogg(tmp_music, os.path.join(OUT, "music_loop.ogg"), bitrate="80k")

    # Subtle warm store ambience (filtered gentle room hum)
    rng = np.random.default_rng(42)
    amb_n = int(SR * 6.0)
    noise = rng.normal(0, 1, amb_n)
    # Simple moving-average lowpass for cozy distant bustle
    kernel = np.ones(48) / 48.0
    smooth = np.convolve(noise, kernel, mode="same") * 0.28
    smooth += np.sin(2 * math.pi * 60.0 * np.arange(amb_n) / SR) * 0.015
    fade = int(SR * 0.5)
    smooth[:fade] *= np.linspace(0.0, 1.0, fade)
    smooth[-fade:] *= np.linspace(1.0, 0.0, fade)

    tmp_amb = os.path.join(OUT, "_amb_tmp.wav")
    save_wav(tmp_amb, smooth)
    wav_to_ogg(tmp_amb, os.path.join(OUT, "ambience_store.ogg"), bitrate="48k")


if __name__ == "__main__":
    gen_sfx()
    gen_music_and_ambience()
    print("Generated all audio assets (SFX WAV + music/ambience OGG)!")
