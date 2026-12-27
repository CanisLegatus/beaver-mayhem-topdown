# Maritime: only real recordings, no generated audio

| Asset | Primary source and recordist | License | Source SHA-256 | Edit |
|---|---|---|---|---|
| gull.ogg | [Gull 2](https://commons.wikimedia.org/wiki/File:Gull_2.ogg), avphillips, herring gull at Damariscotta Falls | Public domain, author dedication per file | ccbd57767255152a4def3d5abc57719158bd294748a9da1acc1b064083d1575f | Full 5.7s, short edge fades, mono Vorbis |
| harbor.ogg | [Boat by a wharf 2](https://commons.wikimedia.org/wiki/File:Boat_by_a_wharf_2.ogg), ezwa | Public domain, author dedication per file | 77218d45539bf2d254f05b0d27796b7d5dd43b02353b38929076674a193870bc | 19–44s, EQ, mono Vorbis |
| ocean.ogg | [Nauset Beach](https://commons.wikimedia.org/wiki/File:NausetBeach.ogg), Groov3, real Cape Cod surf | [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/); this edited **sound file** is provided under the same license | e2f7d9cd51bbd54660f261cc890aaed0f53d3df56d4bd6eb7107a199ee10025b | 44–69s, EQ, stereo Vorbis |
| engine.ogg | [WWS Seffle boat engine](https://commons.wikimedia.org/wiki/File:WWS_Seffleboatenginemonorecording.ogg), Work With Sounds / Torsten Nilsson, Swedish boat trip with genuine 1950 engine | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) | 782c3edcb512284cd3c9d962441bc03b56da2e50a80a100d537bc72b671796bf | 210–222s, gentle EQ/fades, mono Vorbis |
| winch.ogg | [WWS Nilsson Model A marine winch engine](https://commons.wikimedia.org/wiki/File:WWS_ModelAhotbulbboatenginemonorecording.ogg), Gustav Berry recording, Work With Sounds / Torsten Nilsson, tested while driving a chain mechanism at Jäders bruk | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) | 14841bac8d0e905090ea9aa1957ae2975d608b8dd2a460578ae2328ba7399a83 | 47–51.2s, trimmed and filtered, mono Vorbis |
| Existing rain and thunder | Reuse unchanged `assets/audio/jobs/guard/watch_rain.ogg` and `watch_thunder.ogg`, [Rain and thunder](https://commons.wikimedia.org/wiki/File:Rain_and_thunder.ogg), Caesar | Public domain, author dedication per file | cbfd7b7504bc4e53d6e56ac8d933ba56f97cc28f15a46800c74c2d8eccb3fa89 | Details in the existing guard recordings ledger |

No music, synthesizer, TTS, or downloaded commercial sounds. Source attribution
applies to the sound assets independently of the Godot source.

## R5 audio pass: continuous recorded soundscape and responsive Foley

The previous short loops are superseded in runtime by the edited recorded
loops below. All sources are openly licensed; no audio generation. The
first and last sections are joined with a raised-cosine crossfade and
lengths differ so layers do not repeatedly coincide. Sound engine gain
and pitch are adjusted smoothly based on actual throttle, speed and hull
motion; the three motor samples are distinct excerpts of **the same real
historic boat engine**, not fabricated sample sets or synthetic RPMs.

| Runtime assets | Verified source | License / attribution / excerpt |
|---|---|---|
| engine_idle / engine_cruise / engine_load | [WWS Seffle boat engine](https://commons.wikimedia.org/wiki/File:WWS_Seffleboatenginemonorecording.ogg) | CC BY 4.0, Work With Sounds / Torsten Nilsson; source SHA256 782c3edcb512284cd3c9d962441bc03b56da2e50a80a100d537bc72b671796bf; 112–160s, 211–275s, 415–464s; 3.8/5.1/3.3s seam overlaps. |
| ocean.ogg | [Nauset Beach](https://commons.wikimedia.org/wiki/File:NausetBeach.ogg), Groov3 | CC BY-SA 4.0 (this edit remains CC BY-SA 4.0); same R4 source; 40–133s, 7.2s loop overlap; filtered gain-matched stereo. |
| harbor.ogg | [Boat by a wharf 2](https://commons.wikimedia.org/wiki/File:Boat_by_a_wharf_2.ogg), ezwa | Public domain, same R4 source; 15–85s, 6s overlap. |
| cabin_hull.ogg | [Anchored boat rolling: below deck recording](https://freesound.org/people/KaleidacousticsAudio/sounds/627067/) — KaleidacousticsAudio | CC0; real boat rocking, creaking and waves under the stern; [HQ preview](https://cdn.freesound.org/previews/627/627067_13875907-hq.mp3) SHA256 75ed4255728be6351e8125545438fa14031cecf7261dd082e1fd4d98cb4a92c4; 4–42s, 4s overlap. |
| throttle_a / b / c | [WWS Sołdek engine order telegraph](https://commons.wikimedia.org/wiki/File:WWS_ShipSodekengineordertelegraph.ogg) | CC BY 4.0, recordist Monika Widzicka — Work With Sounds / Museum of Municipal Engineering; authentic lever and mechanical bell, SHA256 d9fb489c416db9dfa8694e8cc46e4158540ea95e37254dd2033fc77acd1cb13e, trimmed 2.2–3.1s, 12.15–13.15s, 22.1–23.2s. |
| pot_splash / b, rope_catch | [Boat landing at a wharf](https://commons.wikimedia.org/wiki/File:Boat_landing_at_a_wharf.ogg) — ezwa | Public domain dedication per source page; real boat/water contacts adapted for splash/catch Foley; SHA256 82c525ebbb89f6e3e31b081411f16097ea9bbdd6c5a964cd4e4de96ee694ef40; 4.2–5.9s, 14.2–15.9s, 6.5–7.9s. |
| winch | same authentic R4 WWS marine engine/chain work recording above | CC BY 4.0; updated gain/EQ/fades of same 47–51.2s excerpt. |
| control buttons, wheel, book/chart, sorting cloth | Kenney [RPG Audio](https://kenney.nl/assets/rpg-audio) | CC0; existing project assets latch/page/cloth/door, used as tactile recorded Foley, no additional third-party audio. |
| physical footsteps | mikeask [Steps in wood floor](https://opengameart.org/content/steps-in-wood-floor) and existing project credits | CC0; reused the six existing street/step_wood recordings; triggers from actual physical step distance. |
