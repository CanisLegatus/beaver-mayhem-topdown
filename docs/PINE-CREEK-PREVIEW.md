# Pine Creek: Lumberjack neighborhood pilot

This is an opt-in layout on seed 42, zone 4-4. Two adjacent chunks share a plan: the main road and side street, two houses with different room purposes, a garden/farm and working yard, a rural service post, and the province's forestry dispatch station. This is not a map-wide change or a new saved-world format.

- **From the test menu:** Test Options → Pine Creek · District Preview.
- **From Linux:** `godot --path . -- --district-preview` opens directly in the district.
- The prototype cannot overwrite a campaign save. A regular start and loading a campaign use the existing generator and geometry.
- The road graph and drawn road are connected through the district; intersections share real nodes. The HQ retains the old terminal, entrance, fort site and three fleet bays.
- Ordinary roads are still generated outside the pilot; this branch is for review before changing other districts.

Check the playable district with:
```sh
godot --headless --path . --fixed-fps 60 --script tests/district_preview_playthrough.gd -- --seed=42
```

With a graphical display, pass `--capture-dir=/path` after `--` to capture four actual Godot frames of the district, street, and both interiors.
