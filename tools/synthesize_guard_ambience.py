"""Build the three long-progression guard soundscapes from verified CC0 originals."""
from argparse import ArgumentParser
from pathlib import Path
import subprocess

import numpy as np
from scipy import signal

SR = 22050
ROOT = Path("assets/audio/jobs/guard")


def decode(source):
    raw = subprocess.check_output([
        "ffmpeg", "-v", "error", "-i", str(source), "-ar", str(SR),
        "-ac", "2", "-f", "f32le", "-"
    ])
    return np.frombuffer(raw, dtype="<f4").reshape(-1, 2)


def band(x, lo, hi):
    return signal.sosfilt(signal.butter(3, [lo, hi], btype="bandpass", fs=SR, output="sos"), x, axis=0).astype(np.float32)


def level(x, db, dynamic=True):
    # Lower rare peaks, never introduce tones or periodic compression.
    if dynamic:
        limit = max(np.quantile(np.abs(x), 0.991), 1e-6) * 2.4
        x = limit * np.tanh(x / limit)
    return (x * (10.0 ** (db / 20) / max(np.sqrt(np.mean(np.square(x))), 1e-6))).astype(np.float32)


def texture(src, order, target, overlap=3.0):
    """Asymmetric source windows, equal-power internal and final joins."""
    join = int(overlap * SR)
    curve = np.linspace(0, np.pi / 2.0, join, dtype=np.float32)[:, None]
    windows = [
        src[int(start * SR): int(end * SR)] for start, end in order
    ]
    if any(len(window) <= 2 * join for window in windows):
        raise ValueError(f"source shorter than requested window: {order}")
    audio = windows[0].copy()
    for window in windows[1:]:
        audio[-join:] = np.cos(curve) * audio[-join:] + np.sin(curve) * window[:join]
        audio = np.concatenate((audio, window[join:]))
    n = round(target * SR)
    if len(audio) < n + join:
        raise ValueError(f"need at least {target + overlap} seconds, got {len(audio)/SR:.2f}")
    # Output begins after the overlapped start. End meets the next
    # playthrough seamlessly, rather than fading to repetitive dead air.
    audio[n:n + join] = np.cos(curve) * audio[n:n + join] + np.sin(curve) * audio[:join]
    return audio[join:n + join].copy()


def pan(x, pan_value):
    weights = np.sqrt(np.column_stack((1.0 - pan_value, 1.0 + pan_value)))
    return (x.reshape(-1, 1) * weights).astype(np.float32)


def passby(engine, tread, dur, speed, direction, pole, rng):
    n = int(SR * dur)
    t = np.linspace(-1., 1., n, dtype=np.float32)
    pos = np.cumsum(speed * (1.0 - .061 * np.tanh(t * 3.0)), dtype=np.float64)
    motor = np.interp(pos % len(engine), np.arange(len(engine)), engine)
    hum = np.interp((pos * .87) % len(tread), np.arange(len(tread)), tread)
    wind = band((rng.standard_normal((n, 2)) * .2).astype(np.float32), 200, 980).mean(axis=1)
    shape = np.maximum(0., 1. - t * t) ** 2 / (1. + 8.5 * (t - pole) ** 2)
    return pan((motor * .038 + hum * .038 + wind * .10) * shape, .60 * direction * t)


def scatter(x, engine, tread, passes, rng):
    for start, duration, mul, speed, direction, pole in passes:
        sound = passby(engine, tread, duration, speed, direction, pole, rng)
        begin = int(start * SR)
        x[begin:begin + len(sound)] += mul * sound
    return x


def encode(name, x):
    # No runtime synthesis; easy stereo music decode, fixed upper gain.
    peak = np.max(np.abs(x))
    if peak > .95:
        x = x * (.95 / peak)
    subprocess.run([
        "ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR),
        "-ac", "2", "-i", "-", "-c:a", "libvorbis", "-q:a", "1",
        str(ROOT / (name + ".ogg"))
    ], input=x.astype("<f4").tobytes(), check=True)
    print(f"{name}: {len(x)/SR:.1f}s, RMS {20*np.log10(np.sqrt(np.mean(x*x))):.1f} dBFS, "
          f"{(ROOT / (name + '.ogg')).stat().st_size} bytes")


def main():
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("crickets", type=Path)
    parser.add_argument("suburb", type=Path)
    parser.add_argument("birdsong", type=Path)
    a = parser.parse_args()
    rng = np.random.default_rng(576082)
    crickets = band(decode(a.crickets), 1860, 7150)
    suburb = band(decode(a.suburb), 88, 1250)
    birds = band(decode(a.birdsong), 320, 6600)
    motor = level(band(decode("assets/audio/street/engine.ogg"), 98, 550), -7.).mean(axis=1)
    tread = level(band(decode("assets/audio/street/rolling.ogg"), 130, 980), -7.).mean(axis=1)

    base = texture(suburb, [(3, 54), (9, 37), (30, 59)], 96)
    insects = texture(crickets, [(25, 77), (168, 226)], 96)
    evening = level(insects, -17.5) + level(base, -21.2)
    evening = scatter(evening, motor, tread, [
        (2, 8.4, .94, .94, 1, -.06), (23.6, 8.0, 1.33, 1.03, -1, .04),
        (52, 5.4, .72, 1.20, 1, .12), (78, 9.1, 1.10, .89, -1, .02),
    ], rng)
    encode("evening", evening)

    chill = texture(suburb, [(12, 57), (2, 32), (21, 60)], 103)
    insects = texture(crickets, [(85, 135), (260, 331)], 103)
    # Only sparse traces of insects remain at this hour. The road is
    # quieter and darker than in the evening, without suddenly going silent.
    midnight = level(band(insects, 2260, 4800), -32.0) + level(band(chill, 75, 710), -18.3)
    midnight = scatter(midnight, motor, tread, [(45, 9.5, .47, .83, 1, -.05)], rng)
    encode("night", midnight)

    near_birds = texture(birds, [(1, 18), (20, 40), (4, 22), (16, 40), (2, 32)], 83, 2)
    wide = texture(suburb, [(4, 52), (7, 52)], 83)
    dawn = level(near_birds, -19.3) + level(wide, -23.8)
    encode("dawn", dawn)


if __name__ == "__main__":
    main()
