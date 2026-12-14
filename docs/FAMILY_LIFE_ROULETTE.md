# Family Life · new-game appearance roulette

New Game opens the roulette. Its fixed marker selects one of ten equally
likely cosmetic appearances. The UI shows the preselected result with an
accelerating track, mechanical detents, long brake and a brief final impact.
Back cancels without applying the look or overwriting a save. Continue and
Load bypass the screen; the look ID belongs to the saved playthrough.
Older saves without an ID use the existing classic outfit. An appearance
changes only presentation, never the player collider, HP, weapons or stats.

## Asset provenance

The two approved character sheets were turned into transparent bitmap
atlases with built-in ImageGen, then their isolated characters were trimmed
and padded to consistent canvas dimensions. The menu portraits are 280×360;
gameplay textures 256×256. Identifiers 01–10 are shared by both sets. The
classic variant uses the original six in-game frames; new variants use their
own overhead artwork with the runtime breathing, stride, aim, recoil and
fall presentation. No additional directional animation frames are claimed.
The empty sawmill is an ImageGen edit of the approved menu reference,
resized and encoded to WebP. Lettering and controls are not baked into it.

Five original, seeded, layered modal-synthesis WAVs supply startup,
three detents and latch/bell. The generator is
`tools/synthesize_family_roulette.py` (run in the desired output directory).
They use no external recordings or samples. The screen obeys the current SFX
mute state and bounds the detent rate independently of framerate.
