#!/bin/bash
# Compiles whole modules from source and compares the interface file, the object and the messages of each with those of `ghc -O0 -c`.
#
# run.sh             all cases
# run.sh CASE..      these: folders next to this file
#
# A case is a folder of Haskell files. `options` in it has flags for GHC, `sources` names files from elsewhere (one path a line, from the folder on) that belong
# to it too. GHC's files stay in out/compile/CASE until the case or the exporter changes. The tool is built again when a file in src/ is newer; TOOL names
# another one, and then nothing is built.
set -e
cd "$(dirname "$0")/../.."
command -v blood > /dev/null || . tools/env.sh
export GHC=${GHC:-/nix/store/149bdvyldc5jg3wb1d6klmljn9wwab4i-ghc-9.8.4/bin/ghc}
mkdir -p out/compile
[ -x out/stages ] || tools/oracle/stages/build.sh "$PWD/out/stages" > out/compile/log 2>&1 || { cat out/compile/log; exit 1; }
[ -f out/hi/index.txt ] || bash tests/hi/setup.sh > out/compile/log 2>&1 || { cat out/compile/log; exit 1; }
if [ -z "$TOOL" ]; then
    TOOL=$PWD/out/compile-tool
    if [ ! -x "$TOOL" ] || [ -n "$(find src -name '*.blood' -newer "$TOOL" -print -quit)" ]; then
        sh tests/build-tool.sh fhc.exact.core.compiletool.main "$TOOL" > out/compile/log 2>&1 || { cat out/compile/log; exit 1; }
    fi
fi
python3 -I tests/compile/cases.py "$TOOL" "$@"
