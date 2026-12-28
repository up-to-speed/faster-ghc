#!/bin/bash
# Builds a project's missing packages twice with fhc, once with GHC alone and once with fhc's exact compiler, and compares every file (compilers.py).
# Prints how long each took, and which modules GHC still had to compile and why.
#
# compilers.sh PROJECT [COMPONENT..]      PROJECT is a directory with a .cabal file or a cabal.project
#
# Needs GHC 9.8.4 on PATH. The package index and the archives come from the user's cache, which is only read; everything else is written to a temporary
# directory, up to 2 GB for a project with 180 packages. FHC_PROGRAM names a program to test; without it this builds one. JOBS=4 has it use 4 processes.
set -u
here=$(cd "$(dirname "$0")" && pwd); project=$(cd "$1" && pwd) || exit 1; shift
cd "$here/../.."
tmp=$(mktemp -d) && tmp=$(cd "$tmp" && pwd -P) || exit 1; trap 'rm -rf "$tmp"' EXIT
fhc=${FHC_PROGRAM:-$tmp/fhc}
if [ -z "${FHC_PROGRAM:-}" ]; then
    command -v blood > /dev/null || . tools/env.sh
    blood build fhc.main -o "$fhc" > "$tmp/log" 2>&1 || { cat "$tmp/log"; exit 1; }
fi
export FHC_HOME=$PWD FHC_CACHE=$tmp/cache GHC=${GHC:-$(command -v ghc)}
mkdir -p "$tmp/home/.cache/cabal" "$tmp/home/.config" && cp -cR "$HOME/.cache/cabal/packages" "$tmp/home/.cache/cabal/packages"
export HOME=$tmp/home
cp -cR "$project" "$tmp/project"; cd "$tmp/project" || exit 1
[ $# -gt 0 ] || set -- all
seconds() { python3 -I -c 'import sys, time, subprocess; t = time.time(); r = subprocess.run(sys.argv[2:]).returncode; print("%s: %.1f s, status %d" % (sys.argv[1], time.time() - t, r))' "$@"; }
for way in ghc exact; do
    rm -rf dist-newstyle/fhc "$tmp/cache/store" "$tmp/cache/packages"
    FHC_PACKAGES=$([ $way = ghc ] && echo ghc) seconds "$way" "$fhc" --store-dir="$tmp/none" build "$@" -v2 ${JOBS:+-j$JOBS} > "$tmp/$way.log" 2>&1
    tail -1 "$tmp/$way.log"
    # A process that nobody waits for deletes what the build has left behind.
    for _ in $(seq 200); do [ -z "$(ls -d "$tmp"/cache/store/*/building.* 2> /dev/null)" ] && break; sleep 0.3; done
    mv "$tmp/cache/store" "$tmp/$way" || { tail -20 "$tmp/$way.log"; exit 1; }
done
grep '^GHC compiles \|^fhc compiled' "$tmp/exact.log"
python3 -I "$here/compilers.py" "$tmp/ghc" "$tmp/exact"
