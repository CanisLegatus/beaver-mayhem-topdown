#!/usr/bin/env bash
# Pin official unmodified executables, notices and corresponding source.
set -euo pipefail
platform=${1:?linux or android required}
destination=${2:?destination directory required}
case "$platform" in
 linux) upstream=linux-x86-64; sha=9defc0d4e55d49c65a6d042f3e571a39fcea499ade6dbe741b53b8c65e03611f; name=stockfish ;;
 android) upstream=android-arm64; sha=ebb24051aa4a222b4daaf049b882ecf1163d370c128fe02316602643f4d5e426; name=libchess_stockfish.so ;;
 *) echo "Unsupported platform: $platform" >&2; exit 2 ;;
esac
mkdir -p "$destination"
destination=$(realpath "$destination")
cache=${STOCKFISH_ARCHIVE_CACHE:-"$destination/.downloads"}
mkdir -p "$cache"
filename=stockfish-$upstream-universal.tar.gz
location="$cache/$filename"
if [[ ! -f "$location" ]]; then
 curl -fL --retry 3 "https://github.com/official-stockfish/Stockfish/releases/download/sf_19/$filename" -o "$location.part"
 mv "$location.part" "$location"
fi
printf '%s  %s\n' "$sha" "$location" | sha256sum -c
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
tar -xzf "$location" -C "$work" "stockfish/stockfish-$upstream-universal" stockfish/Copying.txt stockfish/AUTHORS
install -m 755 "$work/stockfish/stockfish-$upstream-universal" "$destination/$name"
mkdir -p "$destination/notices"
install -m 644 "$work/stockfish/Copying.txt" "$destination/notices/Stockfish-Copying.txt"
install -m 644 "$work/stockfish/AUTHORS" "$destination/notices/Stockfish-AUTHORS"
cat > "$destination/notices/Stockfish-Source.txt" <<INFO
Stockfish 19 by the Stockfish developers (see Stockfish-AUTHORS).
This is an unmodified official executable, run as a separate UCI process.
Stockfish is distributed under the GNU GPL version 3 (Stockfish-Copying.txt).
Release and included source code:
https://github.com/official-stockfish/Stockfish/releases/tag/sf_19
The matching official archive is:
https://github.com/official-stockfish/Stockfish/releases/download/sf_19/$filename
Embedded network (SHA-256 prefix 1a298aa575a0):
https://tests.stockfishchess.org/api/nn/nn-1a298aa575a0.nnue
For a reproducible snapshot including the source and network:
bash tools/chess/stockfish-source.sh <path-to-source.tar.gz>
INFO
