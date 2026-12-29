#!/bin/bash
# Builds `timeline`: `build.sh [OUT]` writes the program OUT (out/timeline).
set -e
cd "$(dirname "$0")"
root=$(cd ../../.. && pwd)
out=${1:-$root/out/timeline}
. "$root/tests/ghc.sh"; ghc=$GHC
objects=$root/out/timeline.build
mkdir -p "$objects" "$(dirname "$out")"
"$ghc" --make -O1 -dynamic -rtsopts "-with-rtsopts=-A64m -K512M -M8g" -threaded -v0 -package ghc -package ghc-boot -DLIBDIR="\"$("$ghc" --print-libdir)\"" \
  -Wall -outputdir "$objects" Main.hs stack.c -o "$out"
