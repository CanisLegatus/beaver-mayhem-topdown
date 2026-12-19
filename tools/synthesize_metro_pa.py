"""Offline developer tool. See assets/audio/metro/ATTRIBUTION.md.
The game ships only compressed recordings, not a model or the TTS runtime.
"""
import argparse
import hashlib
from pathlib import Path
import re
import subprocess
import tempfile
import wave

from piper_tts import PiperVoice, SynthesisConfig

MODEL_SHA = "879bc365cb14d1380e3f5ed6044162ccf54c99f6161871569b7f830aec3ce841"
CONFIG_SHA = "5891b94580ae739a8cdc5d17591db6800333f85164d13599aca893883d99b9eb"
ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets/audio/metro/pa_ru"
VOICE_FILTER = (
    "highpass=f=155,lowpass=f=5700,"
    "acompressor=threshold=0.14:ratio=3:attack=7:release=100:makeup=1.6,"
    "aecho=0.88:0.94:23|42:0.09|0.065,"
    "alimiter=limit=0.82:level=0:latency=1,apad=pad_dur=0.13"
)

def validate(path, expected):
    with open(path, "rb") as file:
        if hashlib.file_digest(file, "sha256").hexdigest() != expected:
            raise SystemExit(f"Wrong Piper revision: {path}")

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("model", type=Path)
    parser.add_argument("--frontier-only", action="store_true")
    args = parser.parse_args()
    model = args.model
    config_path = model.with_suffix(".onnx.json")
    validate(model, MODEL_SHA)
    validate(config_path, CONFIG_SHA)
    voice = PiperVoice.load(model)
    OUT.mkdir(parents=True, exist_ok=True)
    words = (ROOT / "scripts/transit/metro_names.gd").read_text(encoding="utf-8")
    leading = list(re.findall(r'^ "([a-z]+)":"([^"]+)"', words, flags=re.MULTILINE))
    keys = {key for key, _ in leading}
    legacy_keys = {"delyanka", "zaprud", "plotina", "zarech", "kosmo", "sosny", "rynok", "lug", "depo"}
    if not legacy_keys <= keys or len(keys) != len(leading):
        raise SystemExit("Check atlas station names and duplicate keys before rebuilding the PA.")
    clips = [
        ("close", "Осторожно, двери закрываются. Поезд отправляется."),
        ("frontier_terminal", "Здесь заканчивается территория. Конечная для этого поезда. Чтобы продолжить поездку, пересядьте на следующий состав."),
    ]
    if args.frontier_only:
        clips.clear()
    for key, name in leading:
        if args.frontier_only and not key.startswith("wild"):
            continue
        # eSpeak interprets «луга» as the genitive singular (лу́га).
        # Explicit IPA keeps the intended plural, луга́, along with natural pauses.
        if key == "lug":
            name = "Заливные [[ɭuɡˈɑ]]"
        clips.extend([(f"arrival_{key}", f"Станция, {name}."), (f"next_{key}", f"Следующая станция, {name}.")])
    config = SynthesisConfig(length_scale=1.10, noise_scale=.45, noise_w_scale=.29, sentence_silence=.03)
    with tempfile.TemporaryDirectory(prefix="beaver-metro-pa-") as directory:
        tmp = Path(directory) / "pa.wav"
        for key, words in clips:
            with wave.open(str(tmp), "wb") as file:
                voice.synthesize_wav(words, file, config)
            subprocess.run(
                ["ffmpeg", "-v", "error", "-y", "-i", str(tmp), "-af", VOICE_FILTER,
                 "-ac", "1", "-ar", "22050", "-c:a", "libvorbis", "-q:a", "4", str(OUT / (key+".ogg"))],
                check=True,
            )
            print(key, words, flush=True)

if __name__ == "__main__":
    main()
