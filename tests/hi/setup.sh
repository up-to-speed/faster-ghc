#!/bin/bash
# setup.sh: makes in out/hi what tests with real interface files need (a few seconds):
#   builtin.things   what GHC has without any interface file, for `Store.initial`
#   index.txt        unit, module and path of every interface file of GHC and of the cabal store
# Needs out/stages (tools/oracle/stages/build.sh $PWD/out/stages).
set -e
cd "$(dirname "$0")/../.."
mkdir -p out/hi
[ -x out/hi-tool ] || command -v blood > /dev/null || . tools/env.sh
[ -x out/hi-tool ] || sh tests/build-tool.sh fhc.exact.core.hitool.main out/hi-tool > out/hi/log 2>&1 || { cat out/hi/log; exit 1; }
out/stages --builtin out/hi/builtin.things
ghc=${GHC:-/nix/store/149bdvyldc5jg3wb1d6klmljn9wwab4i-ghc-9.8.4/bin/ghc}
find -L "$("$ghc" --print-libdir)" -name '*.hi' | sort -u > out/hi/ghc-files.txt
{ cat out/hi/ghc-files.txt; find -L "$HOME/.local/state/cabal/store/ghc-9.8.4-inplace" -name '*.hi'; } > out/hi/all-files.txt
ulimit -s 65520
out/hi-tool out/hi/builtin.things index out/hi/all-files.txt > out/hi/index.txt
wc -l out/hi/index.txt
