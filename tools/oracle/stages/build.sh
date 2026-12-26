#!/bin/bash
# Builds the exporter: `build.sh [OUT]` writes the program OUT (out/stages). It takes 4 s, and 1 s when nothing changed.
#
# GHC (default: the 9.8.4 the project targets) is the compiler that builds it, and the one it will behave like.
set -e
cd "$(dirname "$0")"
root=$(cd ../../.. && pwd)
out=${1:-$root/out/stages}
ghc=${GHC:-/nix/store/149bdvyldc5jg3wb1d6klmljn9wwab4i-ghc-9.8.4/bin/ghc}
objects=$root/out/stages.build
mkdir -p "$objects" "$(dirname "$out")"
# Dynamic, like GHC itself: splices need that, and the program stays small.
"$ghc" --make -O1 -dynamic -rtsopts "-with-rtsopts=-A64m -K512M -M8g" -threaded -v0 \
  -package ghc -package ghc-boot -i.:"$root/helper" -DLIBDIR="\"$("$ghc" --print-libdir)\"" \
  -Wall -Wno-orphans -Wno-unused-top-binds -Wno-missing-export-lists -outputdir "$objects" Main.hs -o "$out"
