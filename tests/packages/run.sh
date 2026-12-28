#!/bin/bash
# Builds a project's missing packages twice, with cabal and with fhc, each into an empty store of its own, both without
# optimization, and compares the stores: files, registrations, ABI hashes. Prints how long each took and where fhc's time went.
#
# run.sh PROJECT [COMPONENT..]      PROJECT is a directory with a .cabal file or a cabal.project
#
# Needs GHC 9.8.4 and cabal 3.14.1.0 on PATH. The package index and the archives come from the user's cache, which is
# only read; everything else is written to a temporary directory, 300 MB for a project with 180 packages.
set -u
here=$(cd "$(dirname "$0")" && pwd); project=$(cd "$1" && pwd) || exit 1; shift
cd "$here/../.."; command -v blood > /dev/null || . tools/env.sh
tmp=$(mktemp -d) && tmp=$(cd "$tmp" && pwd -P) || exit 1; trap 'rm -rf "$tmp"' EXIT
blood build fhc.main -o "$tmp/fhc" > "$tmp/log" 2>&1 || { cat "$tmp/log"; exit 1; }
export FHC_HOME=$PWD FHC_CACHE=$tmp/cache
mkdir -p "$tmp/home/.cache/cabal" "$tmp/home/.config" && cp -cR "$HOME/.cache/cabal/packages" "$tmp/home/.cache/cabal/packages"
export HOME=$tmp/home
cp -cR "$project" "$tmp/project"; cd "$tmp/project" || exit 1; rm -rf dist-newstyle/fhc
printf '\npackage *\n  optimization: False\n' >> cabal.project.local
[ -f cabal.project ] || ls ./*.cabal > /dev/null || exit 1
[ $# -gt 0 ] || set -- all
seconds() { python3 -I -c 'import sys, time, subprocess; t = time.time(); r = subprocess.run(sys.argv[2:]).returncode; print("%s: %.1f s, status %d" % (sys.argv[1], time.time() - t, r))' "$@"; }
seconds cabal cabal --store-dir="$tmp/cabal" build "$@" --only-dependencies --builddir="$tmp/dist" > "$tmp/cabal.log" 2>&1; tail -1 "$tmp/cabal.log"
# Packages that ask for optimization themselves get it here, as cabal gives it to them.
FHC_PACKAGES=optimized seconds fhc "$tmp/fhc" --store-dir="$tmp/none" build "$@" -v2 > "$tmp/fhc.log" 2>&1; tail -1 "$tmp/fhc.log"
python3 -I "$here/steps.py" "$tmp/fhc.log" 5
python3 -I "$here/compare.py" "$tmp/cabal/ghc-9.8.4-inplace" "$(echo "$tmp"/cache/optimized/store/*)" 3
