# Old Hamlet: Берёзовка

Open **Options → Neutral · Old Hamlet**, or pass `-- --hamlet-preview`. This is a fixed, playable art and layout reference in the neutral ring on seed 42. Campaign generation, saves and releases are unchanged.

- The road bends between plots and connects to the existing road graph. A north lane and an orchard lane form different approaches to the main street. Dirt shoulders, puddles and wheel ruts stay visible without adding road obstacles. The 176-unit main street has two usable lanes; the narrower 86–91-unit branches are one lane. The test drives two real Tesla Semis past each other and checks the full vehicle envelope on the side branches.
- The weathered izba has a small sleeping room, masonry stove and runner. The shuttered shop has a counter, faded lino and a stock room but is not a service post. The shed has its own worn floor and tools. All three are enterable and reveal the real interior.
- Two actual NPCs, Agafya and Stepan, remain in the village. The other plots are empty; adjacent NPCs are not assigned to the izba.
- Roofs, furniture, orchard foliage and two citizen portraits are separate cut sprites generated for the site's own style.

Headless coverage: `godot --headless --path . --script tests/old_hamlet_playthrough.gd` after asset import. The graphics review workflow captures the real Godot viewport from the same test.
