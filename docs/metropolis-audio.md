# Metropolis audio: scene boundaries, mastering and sources

- The Japanese vocal menu edit exists only in the front-menu flow, fading out
  in ~190 ms when leaving. It doesn't start during gameplay, loading, roulette,
  residence selection, home activities, or an in-game pause. Day/night street
  beds crossfade under spatial traffic, footsteps and district sound.
- The station and actual continuity of the consist own their audio sources.
  Train and motor intensities follow speed; curved rail contact follows
  bends rather than a timed oscillator. The platform and escalator bleed
  away as the carriage leaves; cabin air remains and tunnel air rises.
- The onboard audio uses the current train's operator ID, not terrain owner.
  Conventional trains, especially neutral stock, have prominent wheel and
  chassis noise; neutral stock also has a separately recorded loose-body
  rattle layer. SpaceX uses comparatively quiet wheel layers, a distinct
  electric motor tied to throttle/speed and a soft regenerative braking cue.
  The mechanical train brake cues are emitted during actual deceleration,
  exactly once per run/stop. The PA applies up to 13 dB of ducking to the train
  and scene, and the Master limiter ceiling is −1 dBFS.
- Audio options remain in the existing global configuration. The localized
  car radio has independent level and its previous global mute behavior.
  No music or audio needs a network connection at runtime. Previous menu/game
  scores are kept as source files but excluded from game exports.

## Rebuild
Run `python3 tools/build_metropolis_audio.py /path/to/inputs` from the checkout.
It expects FFmpeg with libvorbis, NumPy and SciPy. Existing checked-in licensed
metro recordings are also read as inputs. Put these names in the input folder:

- `jp-original.ogg`: [original upload](https://upload.wikimedia.org/wikipedia/commons/d/d9/Jp_themesong_2.ogg),
  attribution **Anonymous**, [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/);
  see the [source page](https://commons.wikimedia.org/wiki/File:Jp_themesong_2.ogg).
- `667048-long.mp3`: [day ambience HQ](https://cdn.freesound.org/previews/667/667048_1661766-hq.mp3);
  `668557-long.mp3`: [night ambience HQ](https://cdn.freesound.org/previews/668/668557_1661766-hq.mp3).
  Originals by **felix.blume**, CC0. The converter needs the first 48 seconds.
- `342892.mp3`: [rail/brake HQ](https://cdn.freesound.org/previews/342/342892_4415905-hq.mp3),
  **YleArkisto** / Yle, [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).
  The converter needs the first 11 seconds.

The charged/quiet profiles are fictional game sound design, not operational
specifications for real transport. Full attribution is in [Audio credits](../assets/audio/CREDITS.md)
and [Metro field recordings](../assets/audio/metro/ATTRIBUTION.md).
