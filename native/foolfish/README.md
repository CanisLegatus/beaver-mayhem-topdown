# FoolFish (experimental)
Game rules remain in `guard_durak_rules.gd`; the native component sees only the
dog's hand, exposed table/discard, opponent card count/revealed cards and the
public trump. The panel validates every response and uses the existing
heuristic if the bridge is not loaded, is busy, times out or returns an illegal
move. A closed panel or redeal cancels the request. There is one worker per
bridge; no network, subprocess or Rust calls on the gameplay thread that
perform search. The timed path does not invoke Foolfish's uncapped root exact
solver, so its playing strength is not claimed to match the upstream CLI.
The application never waits on or joins a worker to complete a turn.

Foolfish source: IvanTopGaming/ITG_CardTable commit 97a48aaa4dafa1b9c785e9d6bb1fdebacfc165e4, MIT (see LICENSE-Foolfish). Godot-rust 0.4.5: MPL-2.0. Include all required upstream notices/source links when packaging.

The preview CI builds Linux and Android ARM64 and runs the actual Linux
extension, without publishing an APK or enabling the bridge in a normal
checkout. After the branch gates are green, commit the generated Cargo.lock
before shipping, include the required license notices, materialize the
.gdextension template only alongside the matching binary and verify that
the Android APK really contains its arm64-v8a .so and fallback functions.
