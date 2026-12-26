#!/bin/bash
# Compares src/hsc2hs with the original hsc2hs 0.68.10.
#
# run.sh             the cases in tests/hsc2hs/cases against recorded answers (10 s)
# run.sh --again     records the answers anew; needs the original
# run.sh --corpus    also converts all .hsc files of GHC's libraries and of the packages in $W/hackage with both, and 330 random ones (30 s)
# OURS=PROGRAM       tests that program instead of building one
set -e
cd "$(dirname "$0")/../.."
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
if [ -z "$OURS" ]; then
    . tools/env.sh
    blood build fhc.hsc2hs.main -o "$tmp/hsc2hs-program" > "$tmp/log" 2>&1 || { cat "$tmp/log"; exit 1; }
    OURS=$tmp/hsc2hs-program
fi
export GHC_DIR=${GHC_DIR:-/nix/store/149bdvyldc5jg3wb1d6klmljn9wwab4i-ghc-9.8.4}
export HSC_CC=${HSC_CC:-/nix/store/xpja3ad45p55aryvgng6g9grp8yivvsd-clang-wrapper-19.1.7/bin/cc}
# Our program takes the place of the original in GHC's script, under the same name.
name=hsc2hs-ghc-9.8.4
mkdir "$tmp/program"; ln -s "$(cd "$(dirname "$OURS")" && pwd)/$(basename "$OURS")" "$tmp/program/$name"
sed "s|^executablename=.*|executablename=$tmp/program/$name|" "$GHC_DIR/bin/$name" > "$tmp/ours"; chmod +x "$tmp/ours"
status=0
words=(); corpus=
for w in "$@"; do if [ "$w" = --corpus ]; then corpus=1; else words+=("$w"); fi; done
STEPS_PLACES="GHC=$GHC_DIR CC=$HSC_CC" STEPS_PATH=$(dirname "$HSC_CC") \
    python3 -I tests/steps.py tests/hsc2hs/cases hsc2hs="$tmp/ours" hsc2hs="$GHC_DIR/bin/$name" ${words[@]+"${words[@]}"} || status=1
if [ -n "$corpus" ]; then
    python3 -I tests/hsc2hs/corpus.py "$OURS" out/.steps/corpus || status=1
    python3 -I tests/hsc2hs/random_files.py "$OURS" out/.steps/random || status=1
fi
exit $status
