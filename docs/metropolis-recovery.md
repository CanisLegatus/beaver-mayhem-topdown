# Metropolis recovery: private preview, not a release

The released base world.bmw was recovered from the previously published APK
as identical bytes: SHA-256 5229ce146560aa945b6fc23d32c2fc5ec6d7672b47981715de2cd4ff87409773.
The prior unpushed metropolis commit and companion are unavailable. This
runtime restores the preserved city reader and first 150 lines of the baker;
the local road routing and building authoring tail were reconstructed. This
is a replacement companion, not the lost .bmc or a byte-identical revision.

The geography is unchanged at the scale of the reviewed city: 181 authored
chunks across the same five political areas, 275 local street links, 386
physical lots, 49 separately capturable provinces. The central intersection
and northern faction boundary are still (103620,102820) and (103620,92000).
Connections are checked on actual topology; the city retains Plotina identity
independently of ownership. Lot identities and local details in the recovery
are not asserted compatible with a save made on the lost trial companion.

For a fresh verified base, bake the private preview offline:

    godot --headless --path . --editor --import
    godot --headless --path . --script res://tools/bake_metropolis.gd
    godot --headless --path . --script res://tests/metropolis_recovery_probe.gd
    godot --headless --path . --script res://tests/metropolis_street_reveal.gd

No checkout bootstrap, new game, or save can invoke either bake. The V2 game
requires matching fixed city and frontier-transport packages; absence or
corruption fails closed without runtime generation. There is no substitute
for the missing V1 companion. Generated packages, temporary proof logs and
the import cache are not included in the source commit.

The two delivered 1221×1289 RGBA sheets are newly re-authored from the
reviewed faction references. Runtime uses the original eight crop coordinates
and physical doorstep anchors. They are not byte-identical recoveries; the
plain fallback is used only when a source sheet is unavailable.

On the same pilot curb interval x=104520–105120, road y=102820, genuine
building coverage is 73.3% north and 80.0% south. Longest gaps are 85 and 70
world units respectively. This is measured on the short block between
crossings, not across the whole city. The recovered BMC SHA-256 is
2d4010b1f8da431f9b3ac0624f943d70dd2c2bd4ce3229326605641d1e55ca70.

Fresh Godot 4.7.2 production startup jointly read the base, city and frontier
packages, preserving Plotina, 36 cached pages and a maximum 3×3 scene ring.
The recovered owned-car regression passed all 30 checks including three
real addresses, multi-touch, bus governor, nonblocking cars, physical wall,
F5/F9, ordinary crash death, and delayed recovery of a single wreck.

    # Fresh isolated XDG_DATA_HOME; test deliberately saves and reloads.
    godot --headless --path . --script res://tests/metropolis_personal_car.gd -- --world-30x-metropolis
