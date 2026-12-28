#!/bin/bash
# Compares src/ghc with GHC 9.8.4.
#
# run.sh [--shown N] [CASE..]    the cases in tests/ghc/cases against recorded answers
# run.sh --again [CASE..]        records the answers anew
#
# At the end it looks at the server that runs splices for the commands (servers.py), and at the names of temporary files with C code (c_files.sh).
#
# GHC=PROGRAM     the real GHC 9.8.4 (its `bin/ghc`); without it the first `ghc` in the search path
# OURS=PROGRAM    tests that program instead of building one; it stands in a directory beside `helper`
set -e
cd "$(dirname "$0")/../.."
real=$(python3 -I -c 'import os, sys; print(os.path.realpath(sys.argv[1]))' "${GHC:-$(command -v ghc)}")
if [ -z "$OURS" ]; then
    . tools/env.sh
    mkdir -p out
    OURS=$PWD/out/ghc
    blood build fhc.ghc.main -o "$OURS" --dev > out/ghc.log 2>&1 || { cat out/ghc.log; exit 1; }
fi
mkdir -p out/.steps/cache
status=0
STEPS_READER=tests/ghc/files.py STEPS_PLACES="GHC_ROOT=$(dirname "$(dirname "$real")")" \
    STEPS_ENV="FHC_GHC=$real FHC_GHC_ONLY=1 FHC_CACHE=$PWD/out/.steps/cache" \
    python3 -I tests/steps.py tests/ghc/cases ghc="$OURS" ghc="$real" "$@" || status=1
FHC_CACHE=$PWD/out/.steps/cache python3 -I tests/ghc/servers.py "$OURS" "$real" || status=1
sh tests/ghc/c_files.sh "$OURS" "$real" || status=1
exit $status
