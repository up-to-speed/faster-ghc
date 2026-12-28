#!/bin/bash
# Compares `fhc --cpp`, which stands in for the C preprocessor under GHC, with the C compiler GHC would call.
#
# run.sh [LIST..]   small modules with unusual lines (`cases.py`), and the CPP modules of each LIST; needs ghc on PATH.
#                   FHC_PROGRAM names a built fhc; without it one is built.
set -e
cd "$(dirname "$0")/../.."
. tools/env.sh
tmp=$(mktemp -d) || exit 1; trap 'rm -rf "$tmp"' EXIT
fhc=$FHC_PROGRAM
if [ -z "$fhc" ]; then
    fhc=$tmp/fhc
    blood build fhc.main -o "$fhc" > "$tmp/log" 2>&1 || { cat "$tmp/log"; exit 1; }
fi
python3 tests/cpp/compare.py "$fhc" "$tmp" "$@"
