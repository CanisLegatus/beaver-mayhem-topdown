# The Jigota room

A sealed door in the workshop opens a first-person Godot 3D level. The
2D house and outdoor campaign stay paused. Every entry draws a new connected
brick maze; a short lit range keeps its passages hidden until approached.
The scene uses Compatibility rendering, a bounded 3D SubViewport, flat/retro
materials and simple real collisions. Desktop: WASD, captured mouse, Space
or the throw button. Mobile: left finger walks, right finger looks; tap the
throw button at the lake.

The lake is deliberately quiet. Three swans drift on the water; no
gameplay damage/collision is attached to them. Aim at the bell past them.
Each launched sickle counts once, and only the actual virtual arc contacting
the bell is a hit. Misses can splash, and successive input while one is
in the air is ignored. The third miss plays the reverse pass over the
same recorded walk, then ejects the beaver to the 2D house. A hit swings
the bell and delivers one calibrated impact with bell/roar, chromatic
split and camera shake, plus a short mobile vibration. The return aura
appears in the house. The usual in-game mute applies.

## Charge

Jigota is full for 30 minutes from the last successful return, or from the
beginning of a new campaign. It decays on a real-time expiry independent of
world ticks, pausing and app restarts. A save holds the expiry, not a restored
percentage. Older saves without a deadline get their first charge when loaded.
At zero, player walking speed is 76% of normal and the primary shot interval
is 140% of normal; requests for a dodge are rejected. No debuff is applied
to enemies or the 3D walk. Failure/cancelling never grants a charge.

The workshop door cell and access are protected in the furniture editor.
Existing furniture that used that exact block is kept in stock by the
layout repair rather than discarded. There are no changes to the outside
campaign topology.

## QA

Run `godot --headless --path . --fixed-fps 60 --script tests/jigota.gd -- --legacy-world --seed=42`
after importing. This walks/rewinds the real 3D maze, exercises failed and
successful throws, checks RPG penalties and saves, and checks runtime audio
load. Recorded video uses a scripted faster walk and controlled aim in the
same native scene to show both outcomes; it does not use a mock scene or a
different collision system. Synthetic effects are generated from
`tools/synthesize_jigota.py`; no outside recordings are included.
