# Metropolis V7 in the standard build

The Android Metropolis preset still sets `world_30x_metropolis`, which now
selects District Identity V7 by default. The ordinary desktop source launcher
`-- --world-30x-metropolis` selects the same geography. It does not require the
historical preview flags. This does not change resolution, MSAA, light/shadow
settings, HUD layout, package identity, or release metadata.

The exact accepted V4→V7 map sources were applied from `3e24ea07` onto
`d9244127` (guard supply/radio/polished). The V7 identity companion and its
three inner-district precursors are explicit Android export resources. The
release packaging test compares all ten world assets byte-for-byte against
the stage and requires the guard delivery models and recorded cues as well.

## Existing saves

The old V3 save file `woodland-world-30x-neighborhoods-v3.dat` is never
rewritten or deleted by V7. V7 changed addresses and some building IDs, so it
uses its own `woodland-world-30x-district-identity-v7.dat` rather than applying a
mismatched dynamic delta over new geography. New Game is required for players
without a V7 save, and the Saves panel explains isolation when it finds V3.
Desktop source builds can explicitly use `-- --world-30x-metropolis-v3` to
continue V3 with the unchanged slot. The Android launcher uses the current
geography and does not expose a legacy-map picker.

## Release gates

The production atlas audit verifies the 49 political regions, 41,552 NPCs,
civic sites, residences, metro, guard addresses, connected access roads and
relocated resident routes on the exact packaged assets. The release checks
also exercise default V7 save/load, map pinch-close and reopened movement, the
real guard building/desk, and existing metro routes, job navigation, combat,
and vehicle controls. Mobile performance requires a device, not editor data
export or local Linux tests.
