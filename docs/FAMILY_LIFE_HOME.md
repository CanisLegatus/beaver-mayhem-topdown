# Family Life · player home

The world generator picks an owned plot among the Beaver territories, using
the campaign seed. Door, porch, approach and map icon are separate from the
ordinary residents' housing. Placement rejects river, buildings, faction HQ
access and nearby quest clues. The result is retained in the campaign's
existing save; it does not move when a faction captures the province.

Use the home icon on the world map, then the ground-level **E / Войти домой**
at the porch. The house has an asymmetric cutaway footprint: the porch leads into a vestibule and
then an L-shaped living room, with a wide opening to the kitchen and separate
doors to the bedroom, office, pantry and workshop. A stove, worktop, bed, chair, bookcase and
computer are the ordinary starter furniture. Five owned movable game tables
start in separate rooms: chess in the office, Go in the living room, billiards
in the pantry, Russian «21» in the workshop and a decorative domino table
in the kitchen. A kitchen work surface also offers **Готовить**. The bedroom
bookcase gives a portable copy of **Сказ о Замшеле**; reading stores the bookmark.
Movement uses WASD / arrows or touch, with the outdoor movement model,
a following camera, and the same visual scale as the outdoor player.
The wide kitchen and hall openings have no doors. Walk toward an interior
door or interact near it; its leaf swings away from you, blocks while
closed, and closes again only after you leave the swing area. The porch
uses paired leaves. The workshop’s sealed Jigota gate still starts its
separate trial. The space runs on a
separate canvas; the outside world tree, its rendering, simulation time,
combat, movement and strategic actions are paused while inside. Leaving
returns to the same outside position. Table games use the campaign wallet and keep the outdoor world paused.
There is no automated household simulation.

Approach the computer in the office and interact. There are 32 catalog
objects including the starter computer (not a purchasable duplicate) and 12
floors. Choose a product and press **Купить** to pay with the current
campaign wallet. Purchased objects and materials go to home stock. The
first buyable computer accessories, sinks, refrigerators, rugs, plants and
other variants are ordinary placement objects, not separate appliances
with simulated functions.

**Редактировать дом** switches to the full floor plan and opens the grid. Pick a stored object or tap a placed
object, choose a cell, and tap to place it. Hold/drag on mobile to preview
before releasing; object placement supports rotation and returning to stock.
Unwalkable placements, overlap, occupied doorways and cutting access to
the computer are rejected. Flooring applies to a whole room; swapping an
explicitly installed covering returns it to stock. The editor never
advances the outdoor world.

Use **Сохранить** inside (or F5) to persist the home with the campaign.
Existing v4 and older saves without home data get a starter house at a
seeded plot. Saves from the earlier rectangular interior migrate furniture
into the corresponding rooms, returning any objects that no longer fit to owned
stock. Floor choices stay with their respective rooms, not their old coordinates.
Old saved gameplay, purchased appearance and wallet continue
to load as before. No implicit overwrite occurs when entering, shopping or
editing.

## Verification

Run the native Godot `tests/player_home.gd` check after the editor import.
It covers exterior placement across 15 seed/generation combinations,
determinism, the actual entry gate, room movement and computer proximity,
purchases, native touch vs its synthetic mouse duplicate, blocked doors,
door swing and passage from both sides, wall sliding and overlap recovery,
camera scale, room flooring, furniture movement, new and old layout saves,
and outside timing.
The same tests validate every catalog asset path.
