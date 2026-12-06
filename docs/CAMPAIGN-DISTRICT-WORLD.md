# Procedural district world (generation 7)

Open **Test Options → Procedural World · New Seed** or run `godot --path . -- --district-world --seed=42`. This opens the campaign, not one of the fixed showcases. The separate save can be loaded in Test Options or with F9 while playing this generation. The original Start Exploring button and its save slot remain unchanged until rollout is approved.

## Rules

- The road graph comes first: headquarters, perimeter settlements, bridges and neighboring provinces share a backbone across the whole map. Wide routes are 176 units and can use two passing lanes, including on sampled curves. Local lanes and headquarters approaches have less width. A finer search repairs short driveways when the original road grid misses the entrance.
- Plots are fitted beside real streets on dry terrain, with a reachable front path and sufficient width between buildings. Exact positions, plot sizes/roles and layout handedness vary with the seed. A cramped sector can have fewer lots or preserve its original street rather than block the road. Investigation sites and functioning service posts stay in place.
- Beaver settlements reuse timber buildings and mill workshops; lumber towns have cottage/farm plans and planted yards; SpaceX has hangars, laboratories and paved aprons. Four neutral settlements on the perimeter use the aged rural set with low population. Headquarters use faction art and seed-dependent accents. Every chunk receives a regional art profile. Forest patches, farms, marsh verges and industrial outskirts use their own 16-sprite asset kit, repeated with seeded variation and collision-aware placement. Non-feature buildings use a regional roof and floor palette; story and service buildings keep their original blocking layout and puzzle coordinates.
- Outcast skin, residents, atmosphere and roofs only switch on when the regular strategy code records a successful assault launched from the outer sector. Liberation removes the skin. Streets, walls and saved coordinates do not move on capture.
- Generation 7 is opt-in. The branch does not update the production APK, old campaign saves, or pinned seed-specific pilots.

## Verification

Run `godot --headless --path . --script tests/campaign_district_world.gd` after importing assets. The graphical CI captures four generated neighborhoods, four non-center landscapes, and an actual raid target before and after occupation.
