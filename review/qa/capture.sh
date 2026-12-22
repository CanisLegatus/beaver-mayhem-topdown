#!/usr/bin/env bash
set -uo pipefail
out="$RUNNER_TEMP/evidence"; mkdir -p "$out"; ret=0
for mod in follow metro art; do
 if grep -qx "$mod" review/qa/request.txt; then
    QA_MODE="$mod" bash review/qa/capture-one.sh || ret=1
 fi
done
exit "$ret"
