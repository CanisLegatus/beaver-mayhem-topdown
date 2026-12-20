"""Single bark from existing credited CC0 recording; original close nose exhale."""
import math
import subprocess
from pathlib import Path
import synthesize_guard_audio as foley

ROOT = Path("assets/audio/jobs/guard")


def main():
    subprocess.run([
        "ffmpeg", "-v", "error", "-y", "-i", str(ROOT / "dogs.ogg"),
        "-af", "atrim=start=0.043:end=0.321,asetpts=PTS-STARTPTS,afade=t=in:d=0.010,afade=t=out:st=0.225:d=0.053,equalizer=f=620:t=q:w=1.1:g=2.1,volume=1.25,apad=pad_dur=0.13",
        "-c:a", "libvorbis", "-q:a", "4", str(ROOT / "zhuchka_bark.ogg")
    ], check=True)

    def sigh(t, fast, slow, deep):
        attack = foley.pulse(t, .14, 1.65)
        release = foley.pulse(t-.08, .73, 1.1)
        nasal = (slow-deep)*(.21+.025*math.sin(math.tau*12*t)) + (fast-slow)*.022
        low = foley.tone(t-.10, 106.0, .027, .11) + foley.tone(t-.12, 144.0, .008, .076)
        return attack*.077*slow + release*(nasal + low)
    foley.make("zhuchka_sigh", .85, sigh)


if __name__ == "__main__":
    main()
