#!/usr/bin/env bash
# Export the production preset without Android signing or binary assets upload.
set -euo pipefail
project=${1:?actual Godot project}; parent=${2:?writable scratch}; godot=${3:?pinned engine}
work="$(mktemp -d "$parent/beaver-dialogue-pack-XXXXXX")"
trap 'rm -rf -- "$work"' EXIT
cd "$project"
sha256sum assets/dialogue/corpus.json scripts/social_dialogue/placements.gd \
  assets/books/b_{bell,binding,ledger,map,ovenbook,rest}.txt > "$work/manifest"
# Derive expected placement bytecode independently from the approved script and
# exact original preset using a single-file sterile project at the same res:// path.
mkdir -p "$work/probe/scripts/social_dialogue"
cp export_presets.cfg "$work/probe"
cp scripts/social_dialogue/placements.gd "$work/probe/scripts/social_dialogue"
printf 'config_version=5\n[application]\nconfig/name="Dialogue bytecode reference"\n' > "$work/probe/project.godot"
"$godot" --headless --path "$work/probe" --export-pack 'Android Metropolis V4' "$work/probe.zip"
expected="$(unzip -p "$work/probe.zip" scripts/social_dialogue/placements.gdc | sha256sum | cut -d' ' -f1)"
"$godot" --headless --path "$project" --export-pack 'Android Metropolis V4' "$work/full.zip"
python3 tools/release/check-dialogue-export.py "$work/full.zip" "$work/manifest" --compiled-placement "$expected"
