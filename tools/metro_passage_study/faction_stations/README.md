# Four complete station variants — pre-insertion studio

Each designer owns one independent module named after their faction (`beaver.py`, `redneck.py`, `spacex.py`, `outcast.py`). API `decorate(k,room)` with room `entry`, `shaft` or `platform`. `k` is the project-native watertight Sculta kernel: `k.sheet(name, rows[(x,y,z)], material, thickness)`, `k.rod(name, pts[(x,y,z)], material, radius)`, `k.vessel(name,x,y,z,[(h,r),...],material, lean=0,sides=10)`, `k.along(name,x0,x1,[(y,z)…],mat,thick)`, `k.across(name,z0,z1,[(x,y)…],mat,thick)`; `k.shutter` is NOT the approved asset. Common keys `body,face,iron,accent,glow,brass,dark,wood,moss,cloth,glass,sign`. For custom profile loft use `k.emit`, `k.pos`, `k.fmt`. Use lowercase identifiers with underscores for native shape IDs.

Canonical dimensions: concourse x±5,z−7.65..4 at y=0; active desk x−3.55,z−2.45 with platform windows toward +z; slope x±2.15,z4..16 y=−6.4*(z−4)/12; platforms x±14.3,z16..26.18 and 42.8..53 at y=−6.4; centre service spine behind rails z34.5 at Y−.98; avoid bridge x7..13.12,z23.38 and 45.62, its X13.12 span, station entrance x±2.2 at z15, train door lanes and all transfer/street camera paths. Intent is functioning passenger corridors, not museum displays. Do not edit any game file. Source only, no APK or live integration without user approval.

## Reproduce the actual physical model
`RUIN_STAGE=/tmp/full-station-beaver bash build.sh beaver` (or redneck/spacex/outcast). Requires Python 3, numpy, Pillow; locked local npm tools from the parent directory. Fixed native models and sources are built in the external temporary directory; game/Android does not include them. To reuse strict native masters to produce a different mobile tier: set `PACK_ONLY=1 METRO_LOD=far` with the same stage. Per mesh triangle/bytes/surfaces printed on packing.

`RUIN_MODELS=/tmp/full-station-beaver/near godot --headless --path preview --fixed-fps 120 --script res://test_doors.gd` runs true physics with imported assets. Open the isolated first-person walk scene via `FACTION=beaver RUIN_MODELS=/tmp/full-station-beaver/near godot --path preview`: WASD/arrows, mouse, E/click by the handle. Walking lane remains separate; occupants stop closing doors. Both common corridor doors, the two toilet stalls and the cleaners' closet use separate pivoted Sculta leaves and one shared AnimatableBody3D implementation. No door involves a recycled primitive visible mesh.

Headless-with-graphics captures: `FACTION=beaver RUIN_MODELS=/tmp/full-station-beaver/near RUIN_VIEWS=/tmp/full-station-beaver/views.json CAPTURE_DIR=/tmp/metro-shots SHOTS=entry,platform,descent,wc,staff,first_landmark xvfb-run -a godot --path preview --rendering-method gl_compatibility --audio-driver Dummy --resolution 1160x700 --script res://capture_factions.gd`. Twelve named interior viewpoints plus side track; these are Godot stand views, not production gameplay. The separate Blender Cycles script is only for studio proofs. See geometric and measured-device performance as distinct acceptance gates.

## Maintainer verification and neutral annex
Set `APPROVED_NEUTRAL=/tmp/frozen-neutral-v6/near RUIN_STAGE=/tmp/full-neutral-annex bash build_neutral_annex.sh` (omit APPROVED_NEUTRAL to immediately regenerate frozen source first). Six accepted room/passage GLBs remain byte-identical; only the ticket hall now has two real doorways. Optional rooms and their moving leaves use original neutral material recipes. New court: burst pipe, abandoned lost-and-found, buckled rubbish trolley, cleaning stock. Other factions have consistent physical doors and distinct contents.

After building, `RUIN_VIEWS=$RUIN_STAGE/views.json python3 ../neutral_ruins/clearance.py $RUIN_STAGE/near` samples the signed wide and close views against the actual opaque geometry without using the moving leaves to hide a void.
`RUIN_MODELS=$RUIN_STAGE/near godot --headless --path preview --fixed-fps 60 --script res://test_walk.gd` runs actual capsule motion out of the street pocket, through the concourse and descent, across the footbridge onto the opposite platform, and through the paid U transfer. Hands-on scope is the focused 3D stand, not a released game or executed Android build.

### Shipping candidate vs approval stand

After a near/far build, call `python3 shared_pbr.py --source "$RUIN_STAGE" --out "$MOBILE_SKIN"` once into a NEW directory; it includes the source `views.json` unchanged when present. Deploy both geometry tiers, external pbr/ JPEGs, materials.json **and** the faction-specific light plan. Preserve paths: tiers refer to ../pbr/. Test full GLB/texture semantic equivalence with `python3 test_shared_pbr.py --verify "$RUIN_STAGE" "$MOBILE_SKIN" --godot "$GODOT"`. Raw PBR-pack bytes aren't an APK size.
`FACTION=beaver RUIN_MODELS="$MOBILE_SKIN/near" RUIN_VIEWS="$MOBILE_SKIN/views.json" "$GODOT" --path preview` opens the walkable review stand, not the live game. E operates physical hinged doors. Capture and walk share the same six-source light pool and section visibility. Native optical A/B uses NATIVE_CULL_AB=1 with the project's capture_factions.gd; compare without substituting headless screenshots.

### Paired mixed-carriage benchmark, desktop only

On an isolated checkout of the actual passenger candidate with its Godot imports ready (metro_platform_flow.gd is required), run:

```sh
FACTION=spacex RUIN_MODELS="$MOBILE_SKIN/near" RUIN_VIEWS="$MOBILE_SKIN/views.json" \
MIXED_OUT="$EVIDENCE" GODOT="$GODOT" bash mixed_benchmark.sh "$IMPORTED_GAME"
```

This walks the actual paid street admission, runs the normal train/commuter controllers and audits every registered standing slot on both platforms with a 26 cm body radius. It samples actual pedestrian centres in motion every ten updates. The station operator can differ from the injected review skin (both are recorded); this is a disposable art/traffic coexistence benchmark, not an integration or Android performance claim. The old and new artwork coexist **in memory**, so memory usage is not comparable. For native renderer counters, set NATIVE_MIXED=1 under X11/OpenGL, optional GPU_SAMPLES=90: during 120 seconds of live simulation, freeze one busy instant for A (original), B (candidate all sections), C (candidate culling), A2 (original). The four PNGs and mixed.json share a camera and passenger/door state. Frame timings are CPU/wall time from one draw to the next (not GPU timer queries, not Android device timings). Reference and candidate must pass the same street entrance, ticket and platform path. Never ship this benchmark, or its temporary save, in the APK.
