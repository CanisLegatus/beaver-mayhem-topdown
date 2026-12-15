# Offline Go (KataGo)

The owned, movable Go table starts in the living room. Playing is local and
requires no account or network service. Each match starts from an empty 9×9,
13×13 or 19×19 Chinese area board, with positional superko and komi 7.5.
KataGo validates all played moves, chooses all opponent moves and scores the
game after two passes. The Godot board is a rendering mirror, not a second AI.

Difficulty is the official Human SL native pre-AlphaZero profile from 20 kyu
to 9 dan, or regular KataGo search. Profiles mimic skill bands, not certified
rank/Elo. A separate move budget caps search. Five opponent characters set
different minimums in fictional game cash. No real-money payment exists.

The room keeps board coordinates and the last-move marker visible, and shows
the current move number or pass. Use the review controls to inspect earlier
positions without changing live turns, wagers or the KataGo session. Export
an SGF file from the record; the game saves it locally and copies the text
when the platform clipboard is available. The interaction is based on the
game-record workflow in [Sabaki](https://sabaki.yichuanshen.de/) and the
[SGF FF4 Go specification](https://www.red-bean.com/sgf/go.html).

## Linux x86-64 (AVX2/FMA)

```sh
tools/go/prepare-katago.sh
KATAGO_DIR="$PWD/builds/go/katago" godot --headless --path . --script tests/go_home.gd -- --legacy-world
```

For an exported Linux game, include the entire prepared `katago` folder
beside the game binary. The script takes the genuine 1.18.0 Eigen Linux
AppImage apart so it does not require FUSE and pins the official GTP binary
archive and networks with SHA-256. The human strength network comes from the
official v1.15.0 distribution; both networks are understood by 1.18.0. Ship
the upstream copyright/license and identify the checkpoints:
`kata1-b6c96-s175395328-d26788732` and `b18c384nbt-humanv0`. The bundled
human checkpoint occupies about 95 MiB compressed.

## Android ARM64

`build-katago-android.sh` builds the unmodified v1.18.0 source with the Eigen
CPU backend and NDK r28c at target API 24. The resulting executable requires
only Android system libraries, and its ARM64 ELF LOAD segments were verified
at 16 KiB alignment. With a full NDK it uses the normal Android CMake
toolchain. The sparse NDK path uses the same platform compiler and sysroot.

Generate pinned resources with `prepare-katago-models.sh assets/go-katago`
before the Godot export; the release builder does this automatically. The
existing APK staging flow places `libgo_katago.so` in the extracted ARM64
native directory before alignment/signing. The game locates it through
AndroidRuntime; the checked model files are lazily copied from the packaged
resources into app-private storage when Go launches. No executable is
copied into writable data. End-to-end device gameplay, memory and battery
use have not been verified. Package insertion and the exact model-cache
copy path were tested independently.

Model attribution and redistribution notice:
https://katagotraining.org/network_license/

The shared Android launcher checks the installed binary using Java File permissions. Godot FileAccess filters out this protected package path.
