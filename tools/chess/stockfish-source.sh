#!/usr/bin/env bash
# Offer this alongside any downloadable Stockfish-enabled game binaries.
set -euo pipefail
out=${1:?source archive path required}
mkdir -p "$(dirname "$out")"
out="$(realpath "$out")"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
to="$tmp/stockfish-19-source"
mkdir "$to"
cache=${STOCKFISH_ARCHIVE_CACHE:-"$tmp/cache"}
STOCKFISH_ARCHIVE_CACHE="$cache" bash "$(dirname "$0")/prepare-stockfish.sh" linux "$tmp/binary"
archive="$cache/stockfish-linux-x86-64-universal.tar.gz"
tar -xzf "$archive" -C "$to" --strip-components=1 stockfish/src stockfish/scripts stockfish/Copying.txt stockfish/AUTHORS stockfish/README.md
network=nn-1a298aa575a0.nnue
nnue_cache=${STOCKFISH_NNUE_CACHE:-"$tmp"}
mkdir -p "$nnue_cache"
if [[ ! -f "$nnue_cache/$network" ]]; then
 curl -fL --retry 3 "https://tests.stockfishchess.org/api/nn/$network" -o "$nnue_cache/$network.part"
 mv "$nnue_cache/$network.part" "$nnue_cache/$network"
fi
printf '%s  %s\n' 1a298aa575a085434d29027978dc36867fe9c5bcea9376654b7a8eba1e52dfc2 "$nnue_cache/$network" | sha256sum -c
install -m 644 "$nnue_cache/$network" "$to/src/$network"
# Include both the normal upstream Makefile and documentation. No game code
# is linked into this component; it is accessed using only standard I/O.
cat > "$to/BUILDING.txt" <<'NOTE'
Stockfish 19 (sf_19); source files and embedded NNUE weight data as supplied
by the Stockfish developers. The official build recipes are available at
https://github.com/official-stockfish/Stockfish/tree/sf_19/.github/workflows
and the provided Makefile is at src/Makefile.
The included build-stockfish-android.sh is the recipe used by this game with
Android NDK r28c. To rebuild: bash build-stockfish-android.sh
/path/to/stockfish-19-source.tar.gz /path/to/output /path/to/android-ndk-r28c
NOTE
install -m 755 "$(dirname "$0")/build-stockfish-android.sh" "$to/build-stockfish-android.sh"
tar -czf "$out" -C "$tmp" stockfish-19-source
