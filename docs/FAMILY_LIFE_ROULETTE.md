# Family Life · new-game appearance roulette

New Game opens the roulette. Its fixed marker selects one of 27 equally
likely cosmetic appearances. The UI shows the preselected result with an
electric drive sound, accelerating and braking track, directional motion
smear, mechanical detents, sparks at the rails, and a final latch impact.
Back cancels without applying the look or overwriting a save. Continue and
Load bypass the screen; the look ID belongs to the saved playthrough.
Older saves without an ID use the existing classic outfit. An appearance
changes only presentation, never the player collider, HP, weapons or stats.
IDs 01–10 retain their established order and meaning; 11–27 are appended.

## Asset provenance

The approved character sheets were turned into transparent bitmap
atlases with built-in ImageGen, then their isolated characters were trimmed
and padded to consistent canvas dimensions. The menu portraits are 280×360;
gameplay textures 256×256. Identifiers 01–27 are shared by both sets. The
classic variant uses the original six in-game frames; new variants use their
own overhead artwork with the runtime breathing, stride, aim, recoil and
fall presentation. No additional directional animation frames are claimed.
The empty sawmill is an ImageGen edit of the approved menu reference,
resized and encoded to WebP. Lettering and controls are not baked into it.
The cashier uniform mark uses the public
[Galamart logo reference](https://galamart.ru/assets/gm-BgHoWQZE.svg);
the mark is not asserted to be original to this project or an endorsement.

Six original layered synthesized WAVs supply startup, three detents, an
electric traction motor with gear chatter, and the final strike/latch.
The generator is `tools/synthesize_family_roulette.py` (run in the desired
output directory). They use no external recordings or samples. The screen
obeys the current SFX mute state, and detents are rate-limited at high speed.

Run `godot --headless --path . --script tests/family_roulette.gd -- --legacy-world`
after importing project assets. The focused test covers the new game route,
all 27 stop indices at different frame cadences, cosmetic-only selection,
repeat rejection, save/load, old and malformed IDs, and respawn.
