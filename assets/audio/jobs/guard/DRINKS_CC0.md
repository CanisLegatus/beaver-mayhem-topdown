# Guard-booth drink Foley

These three audio assets are original procedural Foley, not third-party recordings.
No speech, samples or external audio are embedded. The mix and its source
(`tools/synthesize_guard_drinks.py`) are dedicated to the public domain under
[CC0 1.0 Universal](https://creativecommons.org/publicdomain/zero/1.0/).

| File | Source design | Use |
| --- | --- | --- |
| `kettle_boiling.ogg` | Varied short damped bubbles, band-limited water rumble and steam; loop crossfade | Fade in with increasing heat while switched on; fade out when the thermostat cuts or the power is toggled off |
| `kettle_pour.ogg` | Irregular liquid impacts and a thin stream rising as the cup fills | One shot aligned to the visible spout-to-cup stream |
| `cup_sip.ogg` | Mouth-shaped broadband noise and a short, soft liquid gulp | One shot at cup-to-mouth contact; no voice or exaggerated cartoon pitch |

Rebuild from the repository root with `python3 tools/synthesize_guard_drinks.py`
(NumPy, SciPy, FFmpeg with libvorbis). All are mono Ogg Vorbis at 32 kHz.
