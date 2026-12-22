#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
npm ci --ignore-scripts --no-audit --no-fund
export SCULTA="$PWD/node_modules/.bin/sculta"
export METRO_STAGING="$(mktemp -d)"
export METRO_MODELS="$PWD/preview/models"
for style in beaver redneck spacex outcast neutral; do
  for route in bridge interchange city; do python3 author.py "$style" "$route"; done
done
python3 pack.py
