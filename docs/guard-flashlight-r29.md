# R29 — handheld flashlight and replaceable cells

The guard starts with one installed, fully charged cell and one spare.
A cell gives 60 active seconds of light, independent of the electrical
grid. Switching off, putting away the flashlight, or taking the rifle
does not consume charge. At zero charge the real camera-relative spot
and model switch off, even if all three spare cells are still available.

Three spare positions on the authored tray atop the cabinet are the
storage capacity. The player must walk within reach, inspect the tray
with the context button, and press "Заменить АКБ". A replacement
consumes one physical spare, sets charge to exactly 60 seconds / 100%,
and discards any charge in the previous cell. It cannot be done from
the seated desk. The phone adds a $3 battery row; the original courier
and payment, express, shortage, claims, and delivery animations are
unchanged. All three cells fit the real bag alongside the original
maximum 41 items. Delivery puts cells on the tray but never charges the
installed cell. Charge and spare count are saved separately; older
five-item pending orders remain valid.

The original button foley is reused: DavidGreck, [Switch #5](https://bigsoundbank.com/switch-5-s0321.html), CC0, documented in assets/audio/jobs/guard/RECORDINGS.md. The light stays on during battery/phone/radio/diagnostic inspections; the compact button remains available when hands-on modal controls do not occupy that area. The held model is a mounted
authored GLB; the beam is a real pre-mounted camera-relative
SpotLight3D with shadows. The held rifle and flashlight are mutually
exclusive. The light is independent of grid load.

Godot 4.7.2, Linux headless:
- `tests/guard_flashlight_r29.gd`: 27/27, actual public menu,
  check-in, touchscreen toggles, **60 normal shift seconds** of light,
  real stick walk to the cabinet with light still on during inspection, manual 3→2→1→0 replacement, partial
  charge discarded, no drain when rifle is held, no overlapping held
  model, and old save normalization.
- `tests/guard_flashlight_ledger_r29.gd`: 13/13 (including charge
  persistence, old orders, and delivery without automatic charge).
- `tests/guard_courier_runtime.gd -- brief full`: 170/170,
  44 physically presented/received items, AABB clearance for each new
  battery from every other visible item and bag enclosure.
- Same route `-- brief claim`: 39/39, real shortage and complaint.
  This was the first extended-catalog run before the authored UV label
  revision; the gameplay, item bounds and receipt logic are unchanged.

No physical Android GPU measurement was performed.
