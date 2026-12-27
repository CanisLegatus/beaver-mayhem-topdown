# North Harbor Authority — separate preview
This preview adds the main authority site associated with the approved exterior
direction. It does not replace the game boot scene, World 30× data, export
preset, or any disk save on its own.

## Entry and coordination
- `scenes/port_hub_preview.tscn`: local, self-contained interior/pier proof.
- `scenes/port_city_entry_preview.tscn`: walk actual granite stairs under
  player collision, open the animated door and enter the interior. This stage
  is separate from the tactical map and is not required for the faster direct
  terminal entrance mount at campaign coordinates.
- In the game interface add the `scripts/jobs/port_hub/lab.gd` Control to the
  actual panel, call `bind_campaign(game, game.strategy.state, "zone-3-3")`
  then `begin(game,panel,"port_hub")`, and connect `closed` to restore the
  map, character, and camera at the actual door (~103200,-914, not the berth).
  Port ID `north-harbor-authority`. Registry campaign terminal
  (103200,-900), berth (103200,-1360). Restore original game processing from
  existing shell rather than leaving identical overlapping UIs active.
- `set_weather_provider(callable)` accepts `{day,time,cloud,lightning,formation,
  seed,sea,fog}`. The isolated preview uses a fixed morning astronomy sample;
  the combined scene should share one weather source with maritime.
- By default the pier action dynamically opens `scripts/jobs/maritime/lab.gd`,
  calls `set_voyage` and runs it over the port. It collects `voyage_returned`
  without crediting its indicative earnings; sale/contract settlement pays
  separately in the port. Docking persists the boat, fuel, hull, landed
  species, pot coordinates and sea-clock state. Host may alternatively
  connect `sail_requested(data)` and return the result to `_receive(data)`.
- Ownership, balance, doors, ledger and voyage state persist across scene
  reentry for the same in-memory player. Attach to save serialization
  separately after product approval; this branch neither alters nor claims
  to persist the changes on disk.
- `city_link.gd` binds authoritative destination territory stock. Cargo
  dispatch removes actual market inventory, then credits the bound city's
  stock only on arrival; refusal returns the cargo. The dispatch is an
  authoritative delayed delivery ledger and not a fully modeled road convoy.

## Art & testing
The industry Art Deco terminal uses physical masonry, stepped wings, warm
window framing, fluted sandstone, oxidized copper roofs and an observation
cupola. Quays have pilings/fixtures, modeled boats, cranes/warehouses and
packing inventory. Exterior/fixtures have editable Blender authoring scripts.
The corridor, passenger salon, markets, offices and B1 use modular geometry,
material atlas, solid doors and a physically moving elevator. B1 is a distinct
vaulted archaeological society scene, not a fully simulated civilization.
NPCs use the existing complete rigged Beaver variants, with locally distinct
crew/passenger labels, dialogue and routes; there is not a separate human mesh
or full city schedule migration yet. Existing texture/compatibility/native
viewport semantics remain, no experimental project settings imposed.
Exactly 8 numbered
levels plus B1 are playable, six recast room suites per level. 3D windows,
furniture and hardware are actual scene meshes. Module placement/collisions
are kept separate from triplanar texture UV changes.

Standalone test commands:
```
godot --headless --editor --import --quit
godot --headless --fixed-fps 60 -s tests/port_hub_preview.gd
godot --headless --fixed-fps 60 -s tests/port_exterior_entry.gd
godot --headless --fixed-fps 60 -s tests/port_campaign_binding.gd
```
Use existing atmospherics, character and licensed SFX paths from current game;
no vendored duplicate of those sources. For isolated capture install/copy the
same pre-existing repo dependencies. Adjacent maritime ocean shader is
resolved dynamically, so merge that preview for common physical-state water.
Real audio source attribution is in `assets/jobs/port_hub/CREDITS.md`.
Native screenshots were captured from the actual Godot project using an input
fixture and curated camera positions. Earlier 10-second run proves continuous
physical lift travel; it predates the final art and uses a dummy audio output.
No Android performance result yet and not a release.

Reference-stage limitations: this is the navigable terminal and a partial
quay backdrop, not all North Harbor landscape dressing. Yard tenders are
detailed scenery and are not the launchable trawler. A near/far shared maritime
surface and local horizon fog continuation preserve the sky renderer's upper
projection without a black undersky band. It remains a scalable real-time
approximation, not a meteorologically verified current forecast.

R3 polish replaces decorative blocky tenders by the same modeled maritime
trawler (complete hull, fittings, rails, instruments) dynamically when
maritime is available, with actual mooring rope curves. No source path is
duplicated in this patch. Chilled market counters now have authored visible
whole-fish geometry, translucent-looking crushed ice, cold trays, scales,
auction labels and two buyers, while settlement still uses one verified
ledger. This is a polished location preview, not full long-run orchestration.
