#!/bin/bash
# Compares our cabal with the original (3.14.1.0): the package's unit tests, sessions with stand-ins for GHC's tools, plans for
# 157 packages from Hackage, updates from small repositories of our own, and damaged files. The original's answers are recorded, so it isn't
# needed unless a test is given --again. About a minute.
#
# run.sh [--no-build]    status 0 if everything is the same
set -u
here=$(cd "$(dirname "$0")" && pwd); tree=$(cd "$here/../.." && pwd); cd "$tree"
if [ "${1:-}" != --no-build ]; then
  . tools/env.sh
  for t in "main.main cabal" "mock.main mock"; do
    set -- $t; said=$(blood build "fhc.cabal.$1" -o "out/$2" --dev 2>&1)
    case $said in *rejected*|*error:*) echo "$said"; exit 1 ;; esac
  done
fi
mkdir -p out; status=0
for t in session plans update odd; do python3 "$here/$t.py" > "out/cabal-$t.txt" 2>&1 & eval "$t=\$!"; done
for t in session plans update odd; do eval "wait \$$t" || status=1; cat "out/cabal-$t.txt"; rm "out/cabal-$t.txt"; done
exit $status
