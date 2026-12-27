#!/bin/bash
# Compares our cabal with the original (3.14.1.0): sessions with stand-ins for GHC's tools, plans for 157 packages from Hackage, updates
# from small repositories of our own, commands that look packages up, and damaged files. The original's answers are recorded, so it isn't needed unless a test is given
# --again. Then packages from git as the driver fetches them against the same as our cabal fetches them. About a minute.
#
# run.sh [--no-build]    status 0 if everything is the same
set -u
here=$(cd "$(dirname "$0")" && pwd); tree=$(cd "$here/../.." && pwd); cd "$tree"
if [ "${1:-}" != --no-build ]; then
  . tools/env.sh
  for t in "cabal.main.main cabal" "cabal.mock.main mock" "main fhc"; do
    set -- $t; said=$(blood build "fhc.$1" -o "out/$2" --dev 2>&1)
    case $said in *"ok: built"*) ;; *) echo "$said"; exit 1 ;; esac
  done
fi
mkdir -p out; status=0
for t in session plans update proxy lookup format odd commits; do python3 "$here/$t.py" > "out/cabal-$t.txt" 2>&1 & eval "$t=\$!"; done
for t in session plans update proxy lookup format odd commits; do eval "wait \$$t" || status=1; cat "out/cabal-$t.txt"; rm "out/cabal-$t.txt"; done
# What a difference came from can be looked at in that folder.
[ $status != 0 ] || python3 "$here/places.py"
exit $status
