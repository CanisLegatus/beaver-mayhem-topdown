# Audio credits

- **The Cynic Project** (cynicmusic.com / pixelsphere.org), CC0. [Sirens in Darkness](https://opengameart.org/node/73985), [Crystal Cave](https://opengameart.org/content/crystal-cave-song18), [Mysterious Ambience](https://opengameart.org/content/mysterious-ambience-song21). Converted to Ogg Vorbis and gain-matched.
- **Fantozzi**, CC0. [Grass/Sand & Stone Footsteps](https://opengameart.org/content/fantozzis-footsteps-grasssand-stone), uploaded by qubodup. Twelve exterior steps trimmed, equalized and gain-matched.
- **mikeask**, CC0. [Steps in wood floor](https://opengameart.org/content/steps-in-wood-floor). Six interior steps cut from one recording. A short push from the same recording is layered into the dodge sound.
- **Brian MacIntosh (BMacZero)**, CC0. [Metal Impact Sounds](https://opengameart.org/content/metal-impact-sounds). The short `thud3.wav` layer is filtered and mixed with original synthesized sounds for the log launcher.
- **Kenney**, CC0. [RPG Audio](https://kenney.nl/assets/rpg-audio), [author upload on OpenGameArt](https://opengameart.org/content/50-rpg-sound-effects). Chop, cloth, book and page sounds, knife swings, latch, door and coins. Converted and gain-matched.

## Street and interior foley

The six variations of `street/step_wood`, `step_tile`, `step_soft`, `step_grass` and `step_stone` each use
the same CC0 footsteps credited above (mikeask and Fantozzi). New edits
blend heel/sole transients, filtered board or fabric resonance, short early
room reflections and gain matching. No runtime convolution or procedural
audio generation is required. Mono, Ogg Vorbis, 24 kHz.

## Street traffic and car radio

All five upstream pages identify their individual recordings as
[CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/). The
offline, mono Ogg Vorbis edits in `street/` are gameplay assets. Radio
excerpts are crossfaded on the beat, dynamically levelled and filtered
to suggest the sound coming through a car door. No online radio or
remote files are required.

| Asset | Original & author | File on the linked source page |
|---|---|---|
| engine, rolling | [Racing car engine sound loops](https://opengameart.org/content/racing-car-engine-sound-loops), domasx2 | loop_0.wav |
| radio_swing | [Banana Track](https://opengameart.org/content/banana-track), skrjablin | banana_track.ogg |
| radio_bossa | [Cozy Puzzle In-Game 1](https://opengameart.org/content/cozy-puzzle-in-game-1), MintoDog | cozy_puzzle_in-game_1_bpm118_0.ogg |
| radio_glitch | [Glitch Stairs](https://opengameart.org/content/glitch-stairs), Fupi | glitchstairs_6.ogg |
| radio_rock | [Megasong](https://opengameart.org/content/megasong), Emma_MA | megasong_0.mp3 |

The engine was re-looped with small speed variations and upper-harmonic
reinforcement for phone speakers. Rolling adds synthesized tyre noise and
road seams. The double horn and parked-car alarm are original offline synthesized cues, with no external samples. The emergency siren is a real field recording: [German Police Car](https://freesound.org/people/Breviceps/sounds/581381/) by Breviceps, CC0 1.0, recorded on a mobile phone. Trimmed the close section of the public high-quality MP3 preview (581381_9159316-hq.mp3), mixed to mono, overlapped 70 ms at the loop seam, soft gain-limited and converted to 32 kHz Ogg Vorbis. No synthesized tone added.

### Surface bus doors and departure
`street/bus_door_open.ogg`, `street/bus_door_close.ogg`, `street/bus_depart.ogg`
are original procedural foley (CC0; no third-party sample or voice). The
pneumatic sweep, latch/door resonances and brief piezo chime can be rebuilt with
`python tools/synthesize_bus_cues.py` and FFmpeg. The bus reuses the credited
street engine and rolling recordings rather than a second cabin recording.

### Job acoustics
The fishing reel, water contacts, and line-stress cues in `jobs/fishing/*.ogg`
are original procedural foley (CC0), synthesized by `tools/synthesize_fishing.py`.
The radio receiver creates its oscillator, pulse train and noise in the game from
its fictional tuning and packet state; no outside broadcast or recordings are used.

### Landfill guard night shift

Only recordings are played. No generated sources, synthesized layers, generic-street engine or procedural noise are used here. Every source below was downloaded as the recording’s public **HQ preview**, not the login-only master; its SHA‑256 is pinned. Editing is trimming, high-/low-pass EQ, gain, very short boundary fades, a crossfade for loops, and Vorbis re-encoding. Game playback handles pan, room occlusion and competing cues; there is no extra pitch sweep on cars.

| Source | Recorder | License | Source preview SHA‑256 | Used for; edit ranges in seconds |
| --- | --- | --- | --- | --- |
| [Freesound 212179](https://freesound.org/people/OwlStorm/sounds/212179/) · [HQ MP3](https://cdn.freesound.org/previews/212/212179_140737-hq.mp3) | OwlStorm | [CC0-1.0](https://creativecommons.org/publicdomain/zero/1.0/) | `6ede1db6404afcab27034ac555c17d5b7d20b11641f2c8ae2f582dfa2c00ba5e` | `kettle_boiling.ogg` 23–28; `kettle_boiling_2.ogg` 72–77 |
| [Freesound 213737](https://freesound.org/people/Moonlight%20Dancer/sounds/213737/) · [HQ MP3](https://cdn.freesound.org/previews/213/213737_53430-hq.mp3) | Moonlight Dancer | [CC0-1.0](https://creativecommons.org/publicdomain/zero/1.0/) | `34df0fa45a8c4d65bb4548f950bef54db58ddb5bb5b0659a4db5fb1cd842fc03` | `kettle_pour.ogg` 3.46–4.22; `kettle_pour_2.ogg` 6.87–7.63 |
| [Freesound 244407](https://freesound.org/people/961_Studios/sounds/244407/) · [HQ MP3](https://cdn.freesound.org/previews/244/244407_4474028-hq.mp3) | 961_Studios | [CC0-1.0](https://creativecommons.org/publicdomain/zero/1.0/) | `e111d505efe247bf2510a52585ddc9cdf1294141a9de2841ce37131fde7b1e41` | `road_car_2.ogg` 0–4.2 |
| [Freesound 266897](https://freesound.org/people/strongbot/sounds/266897/) · [HQ MP3](https://cdn.freesound.org/previews/266/266897_313970-hq.mp3) | strongbot | [CC0-1.0](https://creativecommons.org/publicdomain/zero/1.0/) | `b8dd9ce42827b181d84127c54f50932856fe5570f48cce2323fdb5ce87c06255` | `dog_guard_1.ogg` 0.51–1.46; `dog_guard_2.ogg` 14.74–15.77 |
| [Freesound 676379](https://freesound.org/people/morganjbryan/sounds/676379/) · [HQ MP3](https://cdn.freesound.org/previews/676/676379_10165475-hq.mp3) | morganjbryan | [CC0-1.0](https://creativecommons.org/publicdomain/zero/1.0/) | `5019777bdb09a4a173065313a462104f2c3bd122f8f426bb118f3277b2acbd1a` | `cup_sip.ogg` 1.77–3.98 |
| [Freesound 564037](https://freesound.org/people/Dedrendr/sounds/564037/) · [HQ MP3](https://cdn.freesound.org/previews/564/564037_8170250-hq.mp3) | Dedrendr | [CC0-1.0](https://creativecommons.org/publicdomain/zero/1.0/) | `c334972e62694c6600799076e088ef7788679de159e8d6cf2a9dbb23b6335a3e` | `cup_sip_2.ogg` 7.94–9.98 |
| [Freesound 411219](https://freesound.org/people/AndersHolm/sounds/411219/) · [HQ MP3](https://cdn.freesound.org/previews/411/411219_6023964-hq.mp3) | AndersHolm | [CC0-1.0](https://creativecommons.org/publicdomain/zero/1.0/) | `cc3c9c36387d50afbe3cf0df80cbbddd40260c7d0cbb574d4847e756919f75dd` | `cup_sip_3.ogg` 0.22–2.42 |
| [Freesound 444423](https://freesound.org/people/MTJohnson/sounds/444423/) · [HQ MP3](https://cdn.freesound.org/previews/444/444423_8522109-hq.mp3) | MTJohnson | [CC0-1.0](https://creativecommons.org/publicdomain/zero/1.0/) | `26350603c5be90a064cb3b7d97a6a970e39ff148e482a83389f7e0496490ff1d` | `grab.ogg` 2.6–3.98; `loss.ogg` 4.27–5.98 |
| [Freesound 532969](https://freesound.org/people/nataliabm09/sounds/532969/) · [HQ MP3](https://cdn.freesound.org/previews/532/532969_11802318-hq.mp3) | nataliabm09 | [CC0-1.0](https://creativecommons.org/publicdomain/zero/1.0/) | `18ba302ab9f91b4f8b9ffa046b8c5aec47f570c49dc0bd38967b10f7da37360f` | `dog_content_2.ogg` 1.0–1.86 |
| [Freesound 466796](https://freesound.org/people/HogantheLogan/sounds/466796/) · [HQ MP3](https://cdn.freesound.org/previews/466/466796_8451485-hq.mp3) | HogantheLogan | [CC0-1.0](https://creativecommons.org/publicdomain/zero/1.0/) | `011acd4a3aeb12cb10f4b1a75668781676824b36ace62a537c4aa3c45ec74d2d` | `card_slap_1.ogg` 4.3–4.57; `card_slap_2.ogg` 15.75–16.0; `card_slap_3.ogg` 8.73–8.98 |
| [Freesound 520074](https://freesound.org/people/wolfdoctor/sounds/520074/) · [HQ MP3](https://cdn.freesound.org/previews/520/520074_3210738-hq.mp3) | wolfdoctor | [CC0-1.0](https://creativecommons.org/publicdomain/zero/1.0/) | `e075d46fea659b6107e024d720cfc78e7f803ac24fe04b5cd60ef7dcab25935f` | `bang.ogg` 2.46–3.04 |
| [Freesound 535267](https://freesound.org/people/jaythurber/sounds/535267/) · [HQ MP3](https://cdn.freesound.org/previews/535/535267_1259525-hq.mp3) | jaythurber | [CC0-1.0](https://creativecommons.org/publicdomain/zero/1.0/) | `9c921832286a3cdda8f0f73bf5c7d8b0a3e8f044d2c911b0379624c51df75958` | `morning.ogg` 0.48–1.98 |
| [Freesound 576445](https://freesound.org/people/TRP/sounds/576445/) · [HQ MP3](https://cdn.freesound.org/previews/576/576445_97550-hq.mp3) | TRP | [CC0-1.0](https://creativecommons.org/publicdomain/zero/1.0/) | `b55c98004a2d22f9d022fececfb6a8482a0f60307d584eb7c5a028255f52c188` | `warning.ogg` 5.25–6.42 |
| [Freesound 640635](https://freesound.org/people/soundofsong/sounds/640635/) · [HQ MP3](https://cdn.freesound.org/previews/640/640635_9782868-hq.mp3) | soundofsong | [CC0-1.0](https://creativecommons.org/publicdomain/zero/1.0/) | `19d1f88066dccfb474d257ae238ecaf8f1f529e94085d8f0d8d1a59f9d0709d1` | `evening.ogg` 3–32 & 32–57; `night.ogg` 0.5–31 & 31–59; `dawn.ogg` 0.5–58.5 |
| [Freesound 642326](https://freesound.org/people/iainmccurdy/sounds/642326/) · [HQ MP3](https://cdn.freesound.org/previews/642/642326_3655844-hq.mp3) | iainmccurdy | [CC-BY-4.0](https://creativecommons.org/licenses/by/4.0/) | `ee79d22cbdf953ff207b54e840baa777906d5c2894755451324c20ef65a7071e` | `zhuchka_sigh.ogg` 9.34–10.58 |
| [Freesound 773809](https://freesound.org/people/ArttuSal/sounds/773809/) · [HQ MP3](https://cdn.freesound.org/previews/773/773809_16672615-hq.mp3) | ArttuSal | [CC0-1.0](https://creativecommons.org/publicdomain/zero/1.0/) | `01078319ad09ee4f9ad347e960662d2712f21ec94e3c048dbb6770ae9d0428c2` | `road_car_1.ogg` 0–5.2 |
| [Freesound 798842](https://freesound.org/people/WhisperingEarth/sounds/798842/) · [HQ MP3](https://cdn.freesound.org/previews/798/798842_17200815-hq.mp3) | WhisperingEarth | [CC0-1.0](https://creativecommons.org/publicdomain/zero/1.0/) | `1839c3ffb2da81d02ae5bb354999f55b61515508c319e720a9b5c57d2e24bca9` | `dawn.ogg` 0.5–14, 14–27 and 27–40 |
| [Freesound 810306](https://freesound.org/people/kvgarlic/sounds/810306/) · [HQ MP3](https://cdn.freesound.org/previews/810/810306_1050391-hq.mp3) | kvgarlic | [CC0-1.0](https://creativecommons.org/publicdomain/zero/1.0/) | `9b88773ba08a3e421522ad94c14c39c26496a9becb2a468e3927ef83a41bc001` | `evening.ogg` 25–123; `night.ogg` 142–243; `dawn.ogg` 247–345 |
| [Freesound 825629](https://freesound.org/people/qubodup/sounds/825629/) · [HQ MP3](https://cdn.freesound.org/previews/825/825629_71257-hq.mp3) | qubodup | [CC0-1.0](https://creativecommons.org/publicdomain/zero/1.0/) | `e87402fe795225bcd021ad5a719df704e028522c54aa9974a5459fce82a77874` | `dog_content_1.ogg` 1.11–1.82 |
| [Freesound 850822](https://freesound.org/people/Sadiquecat/sounds/850822/) · [HQ MP3](https://cdn.freesound.org/previews/850/850822_5287430-hq.mp3) | Sadiquecat | [CC0-1.0](https://creativecommons.org/publicdomain/zero/1.0/) | `3991aa54ec8fec409fa17b167093d832542a536d8b3acf57e5a8e6a4d02d56f4` | `dog_bark_1.ogg` 0.008–0.42; `dogs.ogg` 0.008–0.49; `zhuchka_bark.ogg` 0.008–0.42 |
| [Freesound 850823](https://freesound.org/people/Sadiquecat/sounds/850823/) · [HQ MP3](https://cdn.freesound.org/previews/850/850823_5287430-hq.mp3) | Sadiquecat | [CC0-1.0](https://creativecommons.org/publicdomain/zero/1.0/) | `db55d143b9dfd2eb47d78f41620d504b23eccb67ab16a9b3eba2e18de0f35a34` | `dog_bark_2.ogg` 0.02–0.47 |

The three long, stereo ambience masters are distinct recorded excerpts arranged into 96 s (evening), 99 s (night) and 96 s (dawn) loops with a two-second crossfade at each loop boundary. The evening recording has crickets above quiet distant urban traffic. Night removes most insect treble and leaves only distant rolling noise above the quiet floor. Dawn uses three nonrepeating bird excerpts with stretches of quiet yard between them. No source excerpt repeats within a phase and there is no generated background. The exact source-to-timeline offsets, EQ, RMS and boundary edits are listed in the `ambiences` section of `RECORDINGS.json`.

CC BY attribution: “Dog Sleeping, Breathing” (Luna performing) by iainmccurdy, [original recording](https://freesound.org/people/iainmccurdy/sounds/642326/), [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Changed: excerpted, band-limited, downmixed/resampled, gain-adjusted, faded and encoded as `zhuchka_sigh.ogg`. No endorsement implied.

Exact EQ, trim and level parameters: `RECORDINGS.json`. To reproduce, download the listed previews as their numeric IDs plus `.mp3`, then run `python3 tools/edit_guard_field_recordings.py /path/to/preview-mp3-directory` from the repository. No network at runtime.

### Woodland districts
The mono Ogg beds under `assets/audio/district/` are original edits of
CC0 1.0 field recordings, with no streaming or identifiable spoken dialogue:
- `square.ogg`: kayaker25, [urbanmarket2](https://freesound.org/people/kayaker25/sounds/849935/).
  A muted crowd bed with a very small baked reflection.
- `verge.ogg` and the quiet backing of `timber.ogg`: Kristoffer_Andersson,
  [Forest Wind, Birds, Creak Trees Quiet](https://freesound.org/people/Kristoffer_Andersson/sounds/687309/).
- `water.ogg`: SamsterBirdies, [Large brook, creek, stream, water sound](https://freesound.org/people/SamsterBirdies/sounds/584270/).
- `timber.ogg`: Comradar, [tree_creak_2](https://freesound.org/people/Comradar/sounds/797992/),
  with original procedural timber contacts.
[CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/). Edits include
equal-power loop overlaps, level/band shaping and mono conversion. Rebuild
from the repository root with `python tools/synthesize_district_audio.py /path/to/previews`
(using Python 3.12.16, FFmpeg 7.1.6, NumPy 2.3.5 and SciPy 1.17.0).
The approved edit uses the following public previews (respectively save as
`849935.mp3`, `687309.mp3`, `584270.mp3`, `797992.mp3`):
[market](https://cdn.freesound.org/previews/849/849935_18576651-hq.mp3),
[forest](https://cdn.freesound.org/previews/687/687309_8407191-hq.mp3),
[brook](https://cdn.freesound.org/previews/584/584270_5487341-hq.mp3),
[wood creak](https://cdn.freesound.org/previews/797/797992_17170252-hq.mp3).
No source music is used. The tests load the committed OGGs rather than
requiring these source recordings or rebuilding the audio.

`district/hangar.ogg` is an original CC0 procedural sound, without samples:
61 seconds of centrifugal air, soft housing resonance and a short, quiet
baked reflection. It plays only at a physically mapped active SpaceX
laboratory or hangar in the Gen9 game. Rebuild with
`python tools/synthesize_district_vent.py` (same FFmpeg/Python/NumPy/SciPy
versions above). No real SpaceX facility recordings, voices or equipment data.

### Evening of Lights

`quarter_civic/evening_bell.ogg` is a short excerpt of
[Gong or Bell, vibrant](https://commons.wikimedia.org/wiki/File:Gong_or_bell_vibrant.ogg)
by stephan, released into the public domain by the original author.
We trimmed a single strike, made it mono, high-passed, softened its tail and
encoded it as non-looping Vorbis. It is not the layered Jigota sound.

### Metropolis menu and street beds
- **Anonymous**, [`/jp/ Themesong 2`](https://commons.wikimedia.org/wiki/File:Jp_themesong_2.ogg).
  Author's original release is documented on the source page; the attribution is
  intentionally **Anonymous**. [CC BY 3.0 Unported](https://creativecommons.org/licenses/by/3.0/).
  The game uses an edited, level-matched and crossfaded stereo excerpt of the
  original Japanese vocal track. The full recording and any linked video are
  **not** bundled. This is the front menu's only non-diegetic music.
- **felix.blume**, [City outskirts in Clayton, New Mexico](https://freesound.org/people/felix.blume/sounds/667048/)
  and [Small city ambience at night in Santa Elena](https://freesound.org/people/felix.blume/sounds/668557/).
  Both original field recordings are [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/).
  `horizon_day.ogg` and `horizon_night.ogg` use EQ, level matching, matched
  1.7-second crossfades and stereo resampling. They blend with game time below
  the existing spatial foley, not as a substitute for it.

See [Metropolis audio build and license details](../../docs/metropolis-audio.md).

## Рабочие припасы / Guard supply recordings

All new sound files are excerpts from real recordings. No synthetic source, AI audio, music or generated layer is used. Hosted original pages are canonical sources; pinned public mirrors supplied bytes when the Freesound CDN would not serve them to this environment. Content has been cut, gain adjusted, filtered or converted to mono Ogg Vorbis, as indicated.

| Game asset | Original recording and license | Verified retrieval and changes |
| --- | --- | --- |
| door_knock.ogg | Macif, [Door knocking (Angry).wav](https://freesound.org/people/Macif/sounds/194365/), [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | [Our Personal Space 2 mirrored Ogg](https://github.com/qirien/personal-space2/blob/4906ab5d61e3276ec5828a0f0ce2d13cd46152dd/game/sfx/knock.ogg), blob 035a998cabbc55086252a97dc1c565f960cedad7; gentle low/high shelf EQ and mono conversion. Creator recorded their own door with Røde NT1-a. |
| phone_pickup.ogg | cookies+policy, [Rotary Phone Pick up and Hang up](https://freesound.org/people/cookies%2Bpolicy/sounds/556491/), CC0 1.0 | [Agent Bridge mirrored pickup edit](https://github.com/RakhimovY/agent-bridge/blob/7f056220d637a4d5f19b780291b112958fa41264/shared/sounds/assets/classic-connected.wav), blob 06b72136d0ec7393a835527708d23c6083c30ec5; 75–455 ms of the pickup edit, shaped boundary fade. |
| bag_zip.ogg | Eelke, [Zipper recording](https://freesound.org/people/Eelke/sounds/176176/), [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/) | [Inventorybags edited opening segment](https://github.com/cx384/inventorybags/blob/0d15603211023fe529642561a3f687ca7638a520/sounds/inventorybags_open_zipper.ogg), blob 78ed38959425ce1731a2dd9d718e0e4a02fa5769; silence trimmed, band filtered, soft fade. |
| metal_can.ogg | CADSoundDesignEmporium, [Can Opening fizzy drink soda pop high quality.wav](https://freesound.org/people/CADSoundDesignEmporium/sounds/513823/), original CC0 1.0 | [Aivatar mirror of recorder's uploaded sample](https://github.com/ruiwuniu/Aivatar-Demo/blob/ce17a986bb2be5c4c9b18447afb586a55a67d8aa/public/audio/cola-can-open.mp3), blob aa10369291f8ede14a0efcd0b518d955881a6636; 100–330 ms of pull ring transient only (the fizzy tail is removed), band filtered, soft fade. |
| radio_squelch.ogg | LukaCafuka, [Walkie-talkie end of transmission](https://freesound.org/people/LukaCafuka/sounds/760245/), CC0 1.0 | [Releveled native-device SFX edit](https://github.com/ibra-kdbra/Alien-three.js/blob/e1b753b8cbee71cf0bbe154c26201ac128e98a21/public/assets/audio/sfx/fx_squelch-x-3.mp3), blob 83caaaf8331f1ee39f93fb718d9b1b09db231d75; band filtered and mono. No actual utterance is claimed. |

| thrashers_nasa_01.ogg | NASA Apollo 11 (1969), U.S. government archival radio communications, [NASA media guidance](https://www.nasa.gov/nasa-brand-center/images-and-media/) | [Original sample mirror, revision d04c537](https://github.com/Jun-Morita/whisperx-webapp/blob/d04c53718f520989fe13013617127c882e2bf194/samples/apollo11_sample.wav), 0.56–7.20 s, trim, lower-band EQ, gentle speed adjustment and compression. [NASA mission audio archive](https://www.nasa.gov/wp-content/uploads/static/history/alsj/a11/a11MissionAudio.html). |
| thrashers_nasa_02.ogg | NASA Apollo 13 (1970), U.S. government archival radio communications, same [NASA media guidance](https://www.nasa.gov/nasa-brand-center/images-and-media/) | [Archival audio mirror, revision 35534c9](https://github.com/ghtomcat/opensim/blob/35534c9fb4b99a9eddf1d33cd92bee1bef4391bb/assets/apollo13/a13_0555519.mp3), 95.10–97.84 / 98.17–100.56 / 101.54–102.83 s, voice-only fragments, low-band EQ and compression. |
| thrashers_nasa_03.ogg | NASA Apollo 11, same media guidance and original sample mirror as 01 | 11.46–13.26 / 14.52–17.36 / 18.72–21.76 s, voice-only fragments, radio EQ and compression. |

Edited historical U.S. government recordings, generally not subject to U.S. copyright; not bespoke voice acting, contemporary operational communication, or evidence of any NASA association/endorsement. No music or generated voices. Russian notice contains fictional game information, rather than a translation of the archival atmosphere.

The cabinet, drawers and rotary-dial mechanical accent reuse in-project Kenney CC0 wood door/latch recordings; packet rustle reuses Kenney recorded page foley; footsteps Fantozzi CC0; car ArttuSal CC0; water Moonlight Dancer CC0. Source details are recorded in the existing audio credits and guard recording manifest. The relatch sound is a fictional game cue, made from the existing cabinet latch recording, not an actual weapon operation.

### Raccoon infestation
- Bryan C. Smith, [Common Raccoon, iNaturalist #377963674](https://www.inaturalist.org/observations/377963674), sound 2055778, CC BY 4.0. Four edited short chitter/vocalization clips.
- John Schmidt (“John”), [Common Raccoon, iNaturalist #234473075](https://www.inaturalist.org/observations/234473075), sound 1155835, CC BY 4.0. One edited vocalization clip.
- Edits include trim, mono conversion, EQ, noise reduction, level and fades. [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).
