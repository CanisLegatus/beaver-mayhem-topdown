# Beaver Mayhem: Android Metropolis V2

`Android Metropolis V2` is an isolated ARM64 preset, package
`org.canislegatus.beavermayhem.world30.metropolis`, and selects the V2 layout
through the `world_30x_metropolis` export feature. It must not replace the
ordinary Android preset, the released `Android World 30x` test, or a V1 city
save. No V1 `.bmc`, editor content, capture/profiling tools or temporary packs
belong in this package. The established audio exclusions still apply.

## Staging and acceptance (Godot 4.7.2 stable)

Use a clean checkout of the exact candidate and the pinned Godot 4.7.2 stable
editor/export templates. Keep the environment and APK assembly separate from
the checkout used for testing personal saves. The atlas trio is generated; do
not commit generated data. Use the already verified base for seed 60,
generation 12 (257×257); if a staged base is missing, build it first with
`res://tools/bake_world30.gd` and compare it with the release base SHA-256
`5229ce146560aa945b6fc23d32c2fc5ec6d7672b47981715de2cd4ff87409773`.
Next use the two in-tree bakers in order, from the staged checkout containing
`scripts/home/residence_atlas.gd`:

```sh
export GODOT=/path/to/godot-4.7.2
"$GODOT" --headless --path . --editor --import
"$GODOT" --headless --path . --script res://tools/bake_metropolis.gd
"$GODOT" --headless --path . --script res://tools/bake_frontier_transit.gd
sha256sum assets/world30/{world.bmw,metropolis-frontage.bmc,frontier-transit.bmt}
"$GODOT" --headless --path . --script res://tests/metropolis_frontier_roads.gd
"$GODOT" --headless --path . --fixed-fps 60 \
  --script res://tests/metropolis_parking.gd -- --world-30x-metropolis --seed=60
"$GODOT" --headless --path . --fixed-fps 60 \
  --script res://tests/metropolis_frontier_transit.gd -- --world-30x-metropolis --seed=60
mkdir -p builds
"$GODOT" --headless --path . --export-pack 'Android Metropolis V2' builds/metropolis-v2-content.zip
python3 tools/release/check-metropolis-contents.py builds/metropolis-v2-content.zip
```

The content ZIP is a local QA artifact, not an APK or a release. The checker
accepts ZIP or APK and verifies all three packaged atlases byte-for-byte, the
five complete metro consists, all 28 frontier PA clips, four Ossuary organ chords,
and the absence of the old city
pack, development diagnostics and excluded audio.

## Android build (release operator only)

Use the existing pinned Android environment (Java 17, SDK 35, build-tools
35.0.1, NDK 28.2.13676358) and the project’s existing Stockfish/KataGo build
and model stages in `tools/release/build-world-30x.sh`. Select
`Android Metropolis V2` instead of `Android World 30x`; do not run the old
preview release script unchanged. Use the approved signing identity from the
release runner; don't generate a new key or store credentials in the repo.
For post-export native engine injection, export an unsigned intermediate by
changing signed mode **only in staging**, apply the existing two engine
packagers, and keep `world.bmw` stored (not doubly deflated) with
`tools/release/world30-apk-asset.py prepare`. Zip-align and then sign using the
existing Android release mechanism. For the final artifact:

1. Run `python3 tools/release/check-metropolis-contents.py --apk-built builds/beaver-mayhem-metropolis-v2-arm64.apk` and the existing atlas helper in `verify` mode.
2. Verify zip alignment, the approved signing certificate, the V2 package ID,
   ARM64 only, both chess/Go native libraries and no `INTERNET` permission.
3. Install and launch the **packaged** app without CLI switches. Enter the V2
   house selection, take a neutral bus and cross a neutral metro boundary,
   save/load, and verify a separately installed released ×30 APK is untouched.
   Do not treat a successful local content export as passing this step.
