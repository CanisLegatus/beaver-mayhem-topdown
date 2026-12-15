# Stockfish 19 integration

The chess room uses a separate, local Stockfish 19 UCI process. GDScript
handles the board and invokes the executable via non-blocking standard I/O.
Stockfish provides both the legal moves and its replies. There is no
substitute engine, Internet service, or executable loaded from player data.

## Linux / editor

```sh
bash tools/chess/prepare-stockfish.sh linux builds/chess
godot --headless --path . --script tests/chess_engine.gd
```

Source/editor builds can also pass an absolute `STOCKFISH_BIN`. For export,
put `stockfish` next to the game executable with executable permissions and
include the contents of `notices/`. The binary is the official x86-64 release,
pinned by archive SHA-256. On first play, Stockfish loads a ~109 MiB in-memory
evaluation model. Both the opponent's calculation time and peak hash memory
are bounded.

## Android ARM64, 16 KiB ELF pages

Use Android NDK r28c (SDK Manager `ndk;28.2.13676358`). The upstream binary
from GitHub is useful for comparison but is **not** our release ARM64 binary:
its ELF LOAD segments are only 4 KiB aligned. We rebuild unmodified, official
Stockfish 19 sources with the same pinned upstream neural net. We use baseline
ARMv8/NEON to avoid requiring optional instructions.

```sh
export STOCKFISH_ARCHIVE_CACHE="$PWD/builds/stockfish-downloads"
export STOCKFISH_NNUE_CACHE="$STOCKFISH_ARCHIVE_CACHE"
bash tools/chess/stockfish-source.sh builds/stockfish-19-source.tar.gz
bash tools/chess/build-stockfish-android.sh builds/stockfish-19-source.tar.gz builds/chess-android \
  "$ANDROID_HOME/ndk/28.2.13676358"
# Export unsigned with Godot first, then add the engine before zipalign/sign:
python3 tools/chess/package-android-engine.py unsigned.apk staged.apk builds/chess-android
zipalign -P 16 -f 4 staged.apk aligned.apk
# Sign with the normal release signer.
```

The staged APK contains the ELF executable as
`lib/arm64-v8a/libchess_stockfish.so` so Package Manager installs it in the
read-only package native directory. The script sets the template's existing
`extractNativeLibs` flag. Godot asks Android's class loader for the extracted path via
`AndroidRuntime` and uses `OS.execute_with_pipe`. Do not copy it to
`user://`: Android permits native package executables but can deny execution
from writable app data. Keep networking disabled.

Before an Android release, verify installation and a real match on an ARM64
device: handshake, select black (engine makes the opening move), select
white, play a legal move, exit during search and reenter, and test a 16 KiB
Android device in addition to the ordinary 4 KiB case. ELF alignment,
ZIP integrity and an upstream engine checksum alone do not prove Android
launch or its package extraction.

## Distribution

Offer `stockfish-19-source.tar.gz` alongside the game binaries, including the
exact evaluation network; ship included upstream GPLv3 and authors notices.
The Linux archive executables and original source are at
[Stockfish 19](https://github.com/official-stockfish/Stockfish/releases/tag/sf_19).
No upstream binaries, weights or NDK downloads belong in Git.

The shared Android launcher checks the installed binary using Java File permissions. Godot FileAccess filters out this protected package path.
