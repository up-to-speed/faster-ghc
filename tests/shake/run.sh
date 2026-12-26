#!/bin/bash
# Compares src/shake with the original shake 0.19.8 as it is without a Shakefile.
#
# run.sh [--shown N] [CASE..]    the cases in tests/shake/cases against recorded answers
# run.sh --again [CASE..]        records the answers anew; needs the original, which tests/shake/original.sh builds in $SHAKE_ORIGINAL
# OURS=PROGRAM                   tests that program instead of building one
set -e
cd "$(dirname "$0")/../.."
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
if [ -z "$OURS" ]; then
    . tools/env.sh
    blood build fhc.shake.main.main -o "$tmp/shake" --dev > "$tmp/log" 2>&1 || { cat "$tmp/log"; exit 1; }
    OURS=$tmp/shake
fi
STEPS_READER=tests/shake/database.py python3 -I tests/steps.py tests/shake/cases shake="$OURS" shake="${SHAKE_ORIGINAL:-/nowhere}/bin/shake" "$@"
