#!/bin/bash
# Compares src/ghc_pkg with the original ghc-pkg 9.8.4.
#
# run.sh             the cases in tests/ghc_pkg/cases against recorded answers, and many at once in one database
# run.sh --again     records the answers anew; needs the original
# run.sh --random    also compares random units, and GHC's own package database, with both. SEED=N takes other units,
#                    NUMBER=N more of those with mistakes.
# OURS=PROGRAM       tests that program instead of building one
set -e
cd "$(dirname "$0")/../.."
tmp=$(mktemp -d) || exit 1; trap 'rm -rf "$tmp"' EXIT
if [ -z "$OURS" ]; then
    . tools/env.sh
    blood build fhc.ghc_pkg.main -o "$tmp/ghc-pkg-program" > "$tmp/log" 2>&1 || { cat "$tmp/log"; exit 1; }
    OURS=$tmp/ghc-pkg-program
fi
. tests/ghc.sh
# Our program takes the place of the original in GHC's script, under the same name.
name=ghc-pkg-9.8.4
mkdir "$tmp/program"; ln -s "$(cd "$(dirname "$OURS")" && pwd)/$(basename "$OURS")" "$tmp/program/$name"
sed "s|^executablename=.*|executablename=$tmp/program/$name|" "$GHC_DIR/bin/$name" > "$tmp/ours"; chmod +x "$tmp/ours"
status=0
words=(); random=
for w in "$@"; do if [ "$w" = --random ]; then random=1; else words+=("$w"); fi; done
STEPS_PLACES="GHC=$GHC_DIR" python3 -I tests/steps.py tests/ghc_pkg/cases ghc-pkg="$tmp/ours" ghc-pkg="$GHC_DIR/bin/$name" ${words[@]+"${words[@]}"} || status=1
[ ${#words[@]} != 0 ] || python3 -I tests/ghc_pkg/at_once.py "$tmp/ours" "$GHC_DIR" out/.steps/at_once || status=1
if [ -n "$random" ]; then python3 -I tests/ghc_pkg/random_units.py "$tmp/ours" "$GHC_DIR" out/.steps/random "${SEED:-1}" "${NUMBER:-300}" || status=1; fi
exit $status
