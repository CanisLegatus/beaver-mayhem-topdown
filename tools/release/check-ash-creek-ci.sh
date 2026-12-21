#!/usr/bin/env bash
# Run in a disposable isolated QA checkout; no signing, APK, upload, or tag.
set -euo pipefail
export GODOT=${GODOT:-godot}
sha256sum -c <<'HASHES'
5229ce146560aa945b6fc23d32c2fc5ec6d7672b47981715de2cd4ff87409773  assets/world30/world.bmw
2d4010b1f8da431f9b3ac0624f943d70dd2c2bd4ce3229326605641d1e55ca70  assets/world30/metropolis-frontage.bmc
477a7bbd34f9eb0cc642d12ad991199bcff262af6671b413ab0a195a56a55adc  assets/world30/frontier-transit.bmt
ddb3ea38f035c94c78ee332dbcb0ecbebfb23976afa249ad57b308fe30d99ba7  assets/world30/ash-street-preview.bmr
HASHES
"$GODOT" --version | grep -Fxq '4.7.2.stable.official.ed1daf0bf'
"$GODOT" --headless --path . -e --import --quit
timeout 240 "$GODOT" --headless --audio-driver Dummy --path . -s tests/ash_loader_gate.gd
for mode in baseline variant; do
 timeout 240 "$GODOT" --headless --audio-driver Dummy --path . -s tests/ash_street_native.gd -- --world-30x-metropolis "$mode"
done
cp assets/world30/ash-street-preview.bmr /tmp/ash-before-bake.bmr
timeout 240 "$GODOT" --headless --audio-driver Dummy --path . -s tests/bake_ash_street_preview.gd
cmp /tmp/ash-before-bake.bmr assets/world30/ash-street-preview.bmr
if [[ "${ASH_NATIVE_AB:-0}" == 1 ]]; then
 for mode in baseline variant variant baseline baseline variant; do
  timeout 540 "$GODOT" --rendering-method gl_compatibility --audio-driver Dummy --path . -s tests/ash_street_native.gd -- --world-30x-metropolis "$mode" bench-low
 done
fi
