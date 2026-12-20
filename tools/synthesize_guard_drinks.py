# SPDX-License-Identifier: CC0-1.0
"""Original procedural Foley. No samples/downloads; requires NumPy, SciPy and FFmpeg."""

from pathlib import Path
import subprocess
import numpy as np
from scipy import signal

RATE = 32000
ROOT = Path(__file__).resolve().parents[1] / "assets/audio/jobs/guard"
rng = np.random.default_rng(20261220)


def noise(n, low, high):
    sos = signal.butter(2, (low, high), btype="bandpass", fs=RATE, output="sos")
    return signal.sosfilt(sos, rng.normal(size=n))


def add_bubble(out, start, duration, freq, end, gain):
    """Damped, pitch-changing burst; bubbles of different apparent radii."""
    offset = int(start * RATE)
    t = np.arange(int(duration * RATE)) / RATE
    if len(t) == 0:
        return
    phase = 2 * np.pi * (freq * t + (end - freq) * t * t / (2 * duration))
    envelope = np.minimum(t / .0018, 1) * np.exp(-5.4 * t / duration)
    motif = gain * envelope * (np.sin(phase) + .27 * np.sin(2.07 * phase))
    np.add.at(out, (offset + np.arange(len(t))) % len(out), motif)


def fade_clip(y, fade_in, fade_out):
    ni, no = int(fade_in * RATE), int(fade_out * RATE)
    y[:ni] *= np.sin(np.linspace(0, np.pi / 2, ni)) ** 2
    y[-no:] *= np.cos(np.linspace(0, np.pi / 2, no)) ** 2


def boil():
    dur, seam = 4., .18
    n = int((dur + seam) * RATE)
    t = np.arange(n) / RATE
    # Deep body rumble and thin steam over irregular, quick bubble releases.
    y = .37 * noise(n, 105, 740) + .074 * noise(n, 1680, 6750)
    y *= .94 + .06 * np.sin(2 * np.pi * .78 * t)
    for start in rng.uniform(.14, dur + seam - .14, 340):
        f = rng.uniform(260, 1100)
        add_bubble(y, start, rng.uniform(.023, .10), f, f * rng.uniform(.58, .90), rng.uniform(.018, .095))
    overlap = int(seam * RATE)
    # Rotate through a crossfade so the loop joins at an ordinary sample.
    ramp = np.sin(np.linspace(0, np.pi / 2, overlap)) ** 2
    y[:overlap] = y[-overlap:] * (1 - ramp) + y[:overlap] * ramp
    return y[:-overlap]


def pour():
    dur = .76
    n = int(dur * RATE)
    t = np.arange(n) / RATE
    p = t / dur
    # Initial drops, heavier continuous stream, then a short ceramic tail.
    y = .23 * noise(n, 390, 2850) + .18 * noise(n, 1300, 6500)
    modulation = .55 + .45 * np.sin(np.pi * p) ** .68
    y *= modulation * (.85 + .15 * np.sin(2 * np.pi * (11 * t + 3.25 * t * t)))
    for start in sorted(rng.uniform(.028, dur - .085, 103)):
        f = rng.uniform(480, 880) + 360 * start / dur
        add_bubble(y, start, rng.uniform(.013, .041), f, f * .71, rng.uniform(.021, .103))
    fade_clip(y, .035, .068)
    return y


def sip():
    dur = .35
    n = int(dur * RATE)
    t = np.arange(n) / RATE
    # A short suction sound from two broad mouth resonances that tighten
    # toward the end. Quiet isolated gulp after the last liquid pop.
    env = np.sin(np.pi * np.minimum(t / .28, 1.)) ** .94
    y = (.31 * noise(n, 510, 1180) + .34 * noise(n, 1480, 3550)) * env
    flutter = 2 * np.pi * (13 * t + 16 * t * t)
    y *= .72 + .28 * np.sin(flutter)
    for start, freq, gain in [(.024, 430, .073), (.067, 555, .057), (.102, 620, .063), (.143, 580, .071), (.198, 380, .12), (.231, 278, .21), (.277, 196, .18)]:
        add_bubble(y, start, .050, freq, freq * .71, gain)
    fade_clip(y, .009, .036)
    return y


def write(name, audio, peak):
    audio *= peak / max(float(np.max(np.abs(audio))), 1e-8)
    ROOT.mkdir(parents=True, exist_ok=True)
    subprocess.run(
        ["ffmpeg", "-hide_banner", "-loglevel", "error", "-f", "s16le", "-ac", "1",
         "-ar", str(RATE), "-i", "pipe:", "-c:a", "libvorbis", "-q:a", "5",
         "-map_metadata", "-1", "-y", str(ROOT / name)],
        input=np.round(audio * 32767).astype("<i2").tobytes(), check=True,
    )


if __name__ == "__main__":
    write("kettle_boiling.ogg", boil(), .83)
    write("kettle_pour.ogg", pour(), .90)
    write("cup_sip.ogg", sip(), .84)
