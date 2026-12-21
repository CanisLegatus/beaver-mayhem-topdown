#!/bin/sh
# Host-only fixture. Not exported.
case "${BEAVER_FOOLFISH_FAULT:-}" in
  crash) ulimit -c 0; kill -ABRT "$$";;
  hang) exec sleep 15;;
  malformed) printf 'transfer 6c\n';;
  oversized) printf '%064d\n' 0;;
  trailing) printf 'pass\ntake\n';;
  *) card=${1#hand:}; card=${card%%,*}; card=${card%% *}; printf 'attack %s\n' "$card";;
esac
