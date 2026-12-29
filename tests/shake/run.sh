#!/bin/bash
# Compares src/shake with the original shake 0.19.8.
#
# run.sh [--shown N] [CASE..]    the cases in tests/shake/cases against recorded answers
# run.sh --again [CASE..]        records the answers anew; needs the original, which tests/shake/original.sh builds in $SHAKE_ORIGINAL
# OURS=PROGRAM                   tests that program instead of building one
# GHC=PROGRAM                    the GHC that compiles Shakefiles; without it the first `ghc` in the search path
# On another machine than a Mac with Apple silicon (tests/all.sh) the original answers there if SHAKE_ORIGINAL names it. Else the recorded answers have to do; some name the machine.
set -e
cd "$(dirname "$0")/../.."
tmp=$(mktemp -d) || exit 1; trap 'rm -rf "$tmp"' EXIT
if [ -z "$OURS" ]; then
    . tools/env.sh
    blood build fhc.shake.main.main -o "$tmp/shake" --dev > "$tmp/log" 2>&1 || { cat "$tmp/log"; exit 1; }
    OURS=$tmp/shake
fi
[ -n "$SHAKE_ORIGINAL" ] || unset STEPS_ANSWERS
STEPS_PATH=$(dirname "${GHC:-$(command -v ghc)}") STEPS_READER=tests/shake/database.py python3 -I tests/steps.py tests/shake/cases shake="$OURS" shake="${SHAKE_ORIGINAL:-/nowhere}/bin/shake" "$@"
