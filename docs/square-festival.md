# Evening of Lights

One local festival on the actual market square, on days 7, 14, 21 … from
19:00 until 21:00 on the same calendar used by the city clock. Its small
physical square notice gives the next day; the usual afternoon fair and its
shopkeeper do not change. Visit near the monument in the window for amber
lights and one short positional bell. If the seed cannot fit a statue, the
light instead uses the existing square work point without adding a collider.
There is no menu, input handler, new vendor, payment or extra crowd.

A detected siege cancels that evening. Muted arrivals consume the bell
without playing it. Leaving the radius, entering or hiding the world, and
muting stop any audible tail without replaying it on return. A new world
instance naturally resets local state; no extra progress is written to saves.

## Integration

After the existing world storefront sign in `Game.start_level`, following
player/strategy setup:

```gdscript
 var festival:=preload("res://scripts/world/square_festival.gd").new()
 if festival.setup(self):world.add_child(festival)
 else:festival.free()
```

This patch does not touch the shared Game/world files. No input hook needed.
The all-resources export includes the existing OGG importer. Make the imported
audio cache from source, never commit it.

## Audio

Processed excerpt of [Gong or Bell, vibrant](https://commons.wikimedia.org/wiki/File:Gong_or_bell_vibrant.ogg),
recorded by stephan and released by the author into the public domain.
Source SHA256 `64c5c902e3075de78b207b00a2daa8349949c598159abac1bc5c9bafdc35cbd6`.
One hit (14.08 s trim starts just before impact), filtered, level-adjusted
and faded to 2.55 s; 22.05 kHz mono Ogg Vorbis. No synthesized bell, dog,
scream or music mixed in.

## Tests

```sh
godot --headless --path . --script tests/square_festival.gd -- --model-only
XDG_DATA_HOME=$(mktemp -d) godot --headless --path . --fixed-fps 60 --script tests/square_festival.gd -- --large-district-test --seed=42
```

Add `--require-hook` after the seed to ensure the actual game entrypoint
installs it. Otherwise native QA can mount it independently. Audio resource,
state and spatial routing checks are not a physical phone audio test.
