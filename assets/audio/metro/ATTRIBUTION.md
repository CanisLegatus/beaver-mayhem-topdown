# Beaver Mayhem — Metro field recordings

The game uses edited excerpts of the following real recordings, not synthesized substitutes. Their licenses apply to the individual audio files; they are not covered by the game code license. Source credits and license links are also embedded in the Ogg Vorbis tags. No source creator is affiliated with this game.

| Game tracks | Original recording and creator | License |
| --- | --- | --- |
| `approach.ogg`, `brake.ogg` | [WWS Metro](https://commons.wikimedia.org/wiki/File:WWS_Metro.ogg) — Work With Sounds / La Fonderie, Saint-Catherine metro station, Brussels | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| `escalator_loop.ogg` | [WWS Escalator](https://commons.wikimedia.org/wiki/File:WWS_Escalator.ogg) — Work With Sounds / La Fonderie | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| `door_open.ogg` | [London Underground 1995 Stock train doors opening](https://commons.wikimedia.org/wiki/File:London_Underground_1995_Stock_train_doors_opening.ogg) — Philt3r | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| `door_close.ogg` | [Train doors closing](https://commons.wikimedia.org/wiki/File:Train_doors_closing.ogg) — ezwa, from PDSounds | [Public domain dedication by author](https://commons.wikimedia.org/wiki/File:Train_doors_closing.ogg#Licensing) |
| `departure.ogg`, `traction_loop.ogg`, `curve_loop.ogg` | [Tokyo subway 5300 VVVF field recording](https://commons.wikimedia.org/wiki/File:Tokyo_Metropolitan_Government_Bureau_of_Transportation_5300_vvvf.ogg) — Chihayasassas | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `rolling_loop.ogg` | [TTC Subway Line 1 Ambience — Museum to Union](https://commons.wikimedia.org/wiki/File:TTC_Subway_Line_1_Ambience_-_Museum_to_Union_(Freesound).ogg) — PascalHD | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| `platform_loop.ogg` | [Union Station Bay Concourse Ambience](https://commons.wikimedia.org/wiki/File:Union_Station_Bay_Concourse_Ambience_(Freesound).ogg) — PascalHD | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| `crowd_loop.ogg` | [Restaurant ambience](https://commons.wikimedia.org/wiki/File:Restaurant_ambience.ogg) — stephan, from PDSounds | [Public domain dedication by author](https://commons.wikimedia.org/wiki/File:Restaurant_ambience.ogg#Licensing) |

**Edits:** Excerpts were cut, equalized, level-adjusted, converted to mono (32 kHz, for world positioning), and re-encoded to Ogg Vorbis. Sustained beds have an overlap crossfade at the loop point. The crowd bed layers two separate portions of the original recording and is filtered to reduce speech intelligibility; it contains no scripted dialogue. Approach, braking, departure, and doors are independently triggered cues.


## Beaver Mayhem Russian metro PA

These are synthetic announcements generated offline with
[Piper TTS 1.9.1](https://github.com/OHF-Voice/piper1-gpl), voice
`ru_RU-denis-medium`. No official metro recording or named public announcer was
imitated. The game ships only the finished mono recordings, never the TTS
engine, weights, dataset or a network dependency. The PA filter and phrases
are authored for this game.

The exact [model card](https://huggingface.co/rhasspy/piper-voices/blob/58a8b9408e89ae616f72cdef2df05ebce43aa58d/ru/ru_RU/denis/medium/MODEL_CARD)
declares the [Nabu Casa Russian volunteer dataset](https://github.com/OHF-Voice/voice-datasets)
CC0 and the `nl_BE-rdh-medium` base CC0. The
[Piper maintainer's license notes](https://github.com/OHF-Voice/piper1-gpl/blob/main/docs/COMMERCIAL_USE.md)
list this retrained Denis checkpoint in the CC0 rdh chain. This is **not**
the old lessac-derived version of the same model filename.

Developer-only rebuild:

1. Install `piper-tts==1.9.1` and FFmpeg.
2. Get the ONNX and companion JSON from the pinned
   [voice revision](https://huggingface.co/rhasspy/piper-voices/tree/58a8b9408e89ae616f72cdef2df05ebce43aa58d/ru/ru_RU/denis/medium).
3. From the repository directory, run `python tools/synthesize_metro_pa.py /path/ru_RU-denis-medium.onnx`.
   The script refuses wrong weight/config hashes.

Weight SHA-256: `879bc365cb14d1380e3f5ed6044162ccf54c99f6161871569b7f830aec3ce841`.
Config SHA-256: `5891b94580ae739a8cdc5d17591db6800333f85164d13599aca893883d99b9eb`.

All new city-station clips and the territorial end-of-service announcement
(frontier_terminal.ogg) use the same verified Denis voice and PA filter.
Terminal clip SHA-256:
fb9713eabddefeb32365cefcb491a6086c5b606cb90694a0134221edf18b6ed8.


The 14 named frontier stations use the same pinned Denis weights, synthesizer
and PA filter; the 28 additional game recordings can be reproduced without
rewriting the established network by appending `--frontier-only` to the build
command above. No model or runtime dependency is included in the game.

## Metropolis remaster
- `brake_metal.ogg` adds [Metal, rails, screeching, train rumbling, brakes, mix](https://freesound.org/people/YleArkisto/sounds/342892/)
  by **YleArkisto**, Finland's public broadcaster's Soundfx archive
  ([CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)), to the already
  credited Brussels Metro recording by **Work With Sounds / La Fonderie**.
  Both cuts are reshaped, band-filtered, mixed and given a short mechanical
  transient. This mix is one position-bound cue and triggers once per stop.
  The onboard `body_rattle_loop.ogg` uses independently shaped cuts from the
  same Yle archive track for the loose shell and joints in neutral stock.
- `tunnel_air_loop.ogg` was cut from the already credited **PascalHD** TTC
  subway recording; `cabin_air_loop.ogg` was cut from the already credited
  **Work With Sounds / La Fonderie** escalator recording. Both are further
  equalized and overlapped into independent loops under CC BY 4.0.
- `electric_power_loop.ogg` and `electric_brake.ogg` are original procedural
  foley for the fictional SpaceX consist, released CC0. They are not real
  company recordings and do not imply endorsement. The runtime still mixes
  the real background, carriage and door recordings described above.

### Hinged station annex doors

`annex_handle_open.ogg` and `annex_latch_close.ogg` are separate excerpts
from [Door (Opening and Closing)](https://freesound.org/people/Breviceps/sounds/457042/)
by **Breviceps**, dedicated to the public domain under
[CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/).
The original field recording was excerpted, high-passed, gain-matched, given
a short tail fade and re-encoded in mono Ogg Vorbis at 32 kHz. No generated audio.
